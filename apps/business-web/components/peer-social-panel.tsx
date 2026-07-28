"use client";

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useState } from "react";
import { apiFetch, PortalApiError } from "@/lib/api";

type PeerLikeState = {
  liked: boolean;
  peerLikeCount: number;
  peerRating: number;
  peerReviewCount: number;
};

type PeerReviewsPayload = {
  reviews: Array<{
    id: string;
    rating: number;
    body?: string | null;
    reviewer_business_name?: string;
    display_name?: string;
    created_at: string;
  }>;
  mine: { id: string; rating: number; body?: string | null } | null;
};

export function PeerSocialPanel({
  businessId,
  subjectBusinessId,
  subjectName,
}: {
  businessId: string;
  subjectBusinessId: string;
  subjectName: string;
}) {
  const qc = useQueryClient();
  const [rating, setRating] = useState(5);
  const [body, setBody] = useState("");
  const [error, setError] = useState("");

  const like = useQuery({
    queryKey: ["peer-like", businessId, subjectBusinessId],
    queryFn: () =>
      apiFetch<PeerLikeState>(
        `/business/peers/${subjectBusinessId}/like?businessId=${businessId}`,
      ),
    enabled: !!businessId && !!subjectBusinessId,
  });

  const reviews = useQuery({
    queryKey: ["peer-reviews", businessId, subjectBusinessId],
    queryFn: () =>
      apiFetch<PeerReviewsPayload>(
        `/business/peers/${subjectBusinessId}/reviews?businessId=${businessId}`,
      ),
    enabled: !!businessId && !!subjectBusinessId,
  });

  const toggleLike = useMutation({
    mutationFn: async () => {
      const liked = like.data?.liked;
      await apiFetch(`/business/peers/${subjectBusinessId}/like?businessId=${businessId}`, {
        method: liked ? "DELETE" : "PUT",
      });
    },
    onSuccess: () => {
      setError("");
      void qc.invalidateQueries({ queryKey: ["peer-like", businessId, subjectBusinessId] });
    },
    onError: (e) => {
      setError(
        e instanceof PortalApiError && e.code === "PEER_INTERACTION_REQUIRED"
          ? "Доступно после переписки"
          : e instanceof Error
            ? e.message
            : String(e),
      );
    },
  });

  const submitReview = useMutation({
    mutationFn: () =>
      apiFetch(`/business/peers/${subjectBusinessId}/reviews?businessId=${businessId}`, {
        method: "POST",
        body: JSON.stringify({ rating, body, language: "ru" }),
      }),
    onSuccess: () => {
      setBody("");
      setError("");
      void qc.invalidateQueries({ queryKey: ["peer-reviews", businessId, subjectBusinessId] });
      void qc.invalidateQueries({ queryKey: ["peer-like", businessId, subjectBusinessId] });
    },
    onError: (e) => {
      setError(
        e instanceof PortalApiError && e.code === "PEER_INTERACTION_REQUIRED"
          ? "Доступно после переписки"
          : e instanceof Error
            ? e.message
            : String(e),
      );
    },
  });

  const mine = reviews.data?.mine;
  const stats = like.data;

  return (
    <section className="panel peer-social">
      <h3>Оценка партнёра · {subjectName}</h3>
      <p className="scan-hint">
        Лайки и отзывы доступны только после B2B-переписки с этим бизнесом.
      </p>
      <div className="toolbar">
        <button
          type="button"
          className="button"
          disabled={toggleLike.isPending}
          onClick={() => toggleLike.mutate()}
        >
          {stats?.liked ? "Убрать лайк" : "Нравится"}
          {typeof stats?.peerLikeCount === "number" ? ` · ${stats.peerLikeCount}` : ""}
        </button>
        <small>
          B2B ★ {stats?.peerRating ?? 0} ({stats?.peerReviewCount ?? 0})
        </small>
      </div>
      <div className="peer-review-form">
        <label>
          Оценка
          <select value={rating} onChange={(e) => setRating(Number(e.target.value))}>
            {[5, 4, 3, 2, 1].map((n) => (
              <option key={n} value={n}>
                {n}
              </option>
            ))}
          </select>
        </label>
        <textarea
          className="input"
          rows={2}
          value={body}
          onChange={(e) => setBody(e.target.value)}
          placeholder={mine ? "Обновить отзыв…" : "Краткий отзыв о партнёре…"}
        />
        <button
          type="button"
          className="button"
          disabled={submitReview.isPending}
          onClick={() => submitReview.mutate()}
        >
          {mine ? "Обновить отзыв" : "Оставить отзыв"}
        </button>
      </div>
      {error && <p className="auth-alert error">{error}</p>}
      <div className="choice-list">
        {(reviews.data?.reviews ?? []).slice(0, 5).map((row) => (
          <div key={row.id}>
            <span>
              <b>
                ★ {row.rating} · {row.reviewer_business_name || row.display_name || "Партнёр"}
              </b>
              <small>{row.body || "Без текста"}</small>
            </span>
          </div>
        ))}
      </div>
    </section>
  );
}
