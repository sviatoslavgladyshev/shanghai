import * as React from "react";

export function Card({ className = "", ...props }: React.HTMLAttributes<HTMLDivElement>) {
  return <div className={`auth-card ${className}`} {...props}/>;
}
export function Input(props: React.InputHTMLAttributes<HTMLInputElement>) {
  return <input className="auth-input" {...props}/>;
}
export function Label(props: React.LabelHTMLAttributes<HTMLLabelElement>) {
  return <label className="auth-label" {...props}/>;
}
export function Button({ className = "", ...props }: React.ButtonHTMLAttributes<HTMLButtonElement>) {
  return <button className={`auth-button ${className}`} {...props}/>;
}
export function Alert({ children, tone = "error" }: {
  children: React.ReactNode; tone?: "error" | "success" | "info";
}) {
  return <div role="alert" className={`auth-alert ${tone}`}>{children}</div>;
}
export function InputOTP(props: Omit<React.InputHTMLAttributes<HTMLInputElement>, "type">) {
  return <Input {...props} type="text" inputMode="numeric" autoComplete="one-time-code"
    maxLength={6} pattern="[0-9]{6}" className="auth-otp"/>;
}
