import { useEffect } from "react";
import { CheckCircle2, X, XCircle } from "lucide-react";

import { cn } from "../lib/cn";

export type ToastTone = "success" | "error";

export interface ToastItem {
  id: number;
  message: string;
  tone: ToastTone;
}

export function ToastViewport({
  toasts,
  onDismiss,
}: {
  toasts: ToastItem[];
  onDismiss: (id: number) => void;
}) {
  return (
    <div className="pointer-events-none fixed inset-x-0 bottom-0 z-[60] flex flex-col items-center gap-2 p-4 sm:inset-x-auto sm:bottom-6 sm:right-6 sm:items-end">
      {toasts.map((toast) => (
        <ToastCard key={toast.id} toast={toast} onDismiss={onDismiss} />
      ))}
    </div>
  );
}

function ToastCard({
  toast,
  onDismiss,
}: {
  toast: ToastItem;
  onDismiss: (id: number) => void;
}) {
  useEffect(() => {
    const timer = window.setTimeout(() => onDismiss(toast.id), 4200);
    return () => window.clearTimeout(timer);
  }, [toast.id, onDismiss]);

  const Icon = toast.tone === "success" ? CheckCircle2 : XCircle;

  return (
    <div
      role="status"
      className={cn(
        "pointer-events-auto h-stack w-full max-w-sm items-start gap-3 rounded-2xl border bg-white px-4 py-3 shadow-[0_20px_45px_-20px_rgba(16,42,46,0.55)]",
        toast.tone === "success" ? "border-[#bfe3d7]" : "border-[#f3c8ba]",
      )}
    >
      <Icon
        className={cn(
          "mt-0.5 h-5 w-5 shrink-0",
          toast.tone === "success" ? "text-brand" : "text-[#c2410c]",
        )}
        aria-hidden
      />
      <p className="flex-1 text-sm font-medium leading-snug text-ink">
        {toast.message}
      </p>
      <button
        type="button"
        onClick={() => onDismiss(toast.id)}
        aria-label="Cerrar notificación"
        className="center h-6 w-6 shrink-0 rounded-full text-ink-soft transition hover:bg-paper hover:text-ink"
      >
        <X className="h-3.5 w-3.5" />
      </button>
    </div>
  );
}
