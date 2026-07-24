import type { Metadata } from "next";
import "./styles.css";
import {AdminAuthProvider} from "@/lib/admin-auth-context";
export const metadata:Metadata={
  title:"Ateno Platform Admin",
  robots:{index:false,follow:false},
  icons:{icon:[{url:"/favicon.ico"}]}
};
export default function Layout({children}:{children:React.ReactNode}){
  return <html lang="en"><body><AdminAuthProvider>{children}</AdminAuthProvider></body></html>;
}
