"""
Cloud Run service for converting .ply files to .glb format.

Triggered by Eventarc when a file is uploaded to Cloud Storage.
"""

import os
import json
import base64
import tempfile
from flask import Flask, request, jsonify
from google.cloud import storage

# Initialize Flask app
app = Flask(__name__)

# Initialize Storage client (lazy loaded)
_storage_client = None

def get_storage_client():
    global _storage_client
    if _storage_client is None:
        _storage_client = storage.Client()
    return _storage_client


@app.route('/', methods=['POST'])
def handle_storage_event():
    """
    Handle Cloud Storage events via Eventarc.
    Converts uploaded .ply files to .glb format.
    """
    # Parse the CloudEvent
    envelope = request.get_json()
    
    if not envelope:
        return jsonify({'error': 'No event data received'}), 400
    
    # Handle Pub/Sub push format
    if 'message' in envelope:
        message = envelope['message']
        if 'data' in message:
            data = json.loads(base64.b64decode(message['data']).decode('utf-8'))
        else:
            data = message
    else:
        # Direct CloudEvent format
        data = envelope.get('data', envelope)
    
    # Extract file info
    file_path = data.get('name')
    bucket_name = data.get('bucket')
    
    if not file_path or not bucket_name:
        print(f"Missing file info: {data}")
        return jsonify({'error': 'Missing file or bucket info'}), 400
    
    # Only process .ply files
    if not file_path.lower().endswith('.ply'):
        print(f"Skipping non-PLY file: {file_path}")
        return jsonify({'skipped': True, 'reason': 'not a PLY file'}), 200
    
    # Skip if this is already a converted file or temporary file
    if '/converted/' in file_path or file_path.startswith('tmp/'):
        print(f"Skipping already processed path: {file_path}")
        return jsonify({'skipped': True, 'reason': 'already processed'}), 200
    
    print(f"Processing PLY file: {file_path} from bucket: {bucket_name}")
    
    try:
        result = convert_ply_to_glb(bucket_name, file_path)
        return jsonify(result), 200
    except Exception as e:
        print(f"Error converting {file_path}: {str(e)}")
        import traceback
        traceback.print_exc()
        return jsonify({'error': str(e)}), 500


def convert_ply_to_glb(bucket_name: str, file_path: str) -> dict:
    """
    Convert a PLY file to GLB format.
    
    Args:
        bucket_name: The GCS bucket name
        file_path: Path to the PLY file in the bucket
        
    Returns:
        dict with conversion results
    """
    # Import heavy libraries only when needed
    import trimesh
    
    client = get_storage_client()
    bucket = client.bucket(bucket_name)
    
    # Create temp directory for processing
    with tempfile.TemporaryDirectory() as temp_dir:
        # Define local file paths
        local_ply_path = os.path.join(temp_dir, 'input.ply')
        local_glb_path = os.path.join(temp_dir, 'output.glb')
        
        # Download the PLY file
        print(f"Downloading {file_path}...")
        blob = bucket.blob(file_path)
        blob.download_to_filename(local_ply_path)
        print(f"Downloaded to {local_ply_path}")
        
        # Load the mesh using trimesh
        print("Loading mesh with trimesh...")
        mesh = trimesh.load(local_ply_path, force='mesh')
        
        # Handle point clouds (no faces) by creating a convex hull
        if hasattr(mesh, 'faces') and (mesh.faces is None or len(mesh.faces) == 0):
            print("Detected point cloud, attempting to create mesh...")
            if hasattr(mesh, 'vertices') and len(mesh.vertices) > 0:
                try:
                    mesh = mesh.convex_hull
                    print("Created convex hull from point cloud")
                except Exception as e:
                    print(f"Could not create convex hull: {e}")
                    raise ValueError("Cannot convert point cloud without faces to GLB")
        
        # Ensure the mesh is valid
        if not hasattr(mesh, 'faces') or mesh.faces is None:
            raise ValueError("Invalid mesh: no faces found")
        
        print(f"Mesh loaded: {len(mesh.vertices)} vertices, {len(mesh.faces)} faces")
        
        # Center the mesh at origin for better viewing
        mesh.vertices -= mesh.centroid
        
        # Export to GLB format
        print("Exporting to GLB format...")
        mesh.export(local_glb_path, file_type='glb')
        print(f"Exported to {local_glb_path}")
        
        # Verify the output file exists and has content
        if not os.path.exists(local_glb_path):
            raise FileNotFoundError("GLB export failed - file not created")
        
        glb_size = os.path.getsize(local_glb_path)
        print(f"GLB file size: {glb_size} bytes")
        
        if glb_size == 0:
            raise ValueError("GLB export failed - empty file")
        
        # Calculate the destination path (replace .ply with .glb)
        glb_storage_path = file_path[:-4] + '.glb'
        
        # Upload the GLB file
        print(f"Uploading GLB to {glb_storage_path}...")
        glb_blob = bucket.blob(glb_storage_path)
        glb_blob.upload_from_filename(
            local_glb_path,
            content_type='model/gltf-binary'
        )
        
        # Set additional metadata
        glb_blob.metadata = {
            'convertedFrom': file_path,
            'converter': 'trimesh'
        }
        glb_blob.patch()
        
        print(f"Successfully converted {file_path} to {glb_storage_path}")
        
        return {
            'success': True,
            'source': file_path,
            'destination': glb_storage_path,
            'size': glb_size
        }


@app.route('/health', methods=['GET'])
def health():
    """Health check endpoint."""
    return jsonify({'status': 'healthy'}), 200


if __name__ == '__main__':
    port = int(os.environ.get('PORT', 8080))
    app.run(host='0.0.0.0', port=port, debug=False)

