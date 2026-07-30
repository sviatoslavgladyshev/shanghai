"use client";

import { Loader2, Send } from "lucide-react";
import {
  ConfirmActionDialog,
  FormDialog,
} from "@/components/shared/form-dialog";
import { roleLabel } from "@/components/workspace/role-labels";
import { Button, Input, Label } from "@/components/ui";
import type { BusinessRole } from "@/lib/business-context";
import { useLocale } from "@/lib/i18n";
import type { ConfirmKind, Member } from "@/components/staff/staff-types";

export function InviteStaffDialog({
  open,
  pending,
  error,
  form,
  grantable,
  onClose,
  onChange,
  onSubmit,
}: {
  open: boolean;
  pending: boolean;
  error: string;
  form: {
    email: string;
    firstName: string;
    role: BusinessRole;
    personalMessage: string;
  };
  grantable: BusinessRole[];
  onClose: () => void;
  onChange: (next: {
    email: string;
    firstName: string;
    role: BusinessRole;
    personalMessage: string;
  }) => void;
  onSubmit: () => void;
}) {
  const { locale } = useLocale();

  return (
    <FormDialog
      open={open}
      onClose={() => {
        if (pending) return;
        onClose();
      }}
      title="Пригласить сотрудника"
      description="Отправим письмо со ссылкой для присоединения к бизнесу."
      footer={
        <>
          <Button
            type="button"
            variant="outline"
            className="h-10 w-auto"
            onClick={onClose}
            disabled={pending}
          >
            Отмена
          </Button>
          <Button
            type="button"
            className="h-10 w-auto gap-2"
            disabled={pending}
            onClick={onSubmit}
          >
            {pending ? (
              <Loader2 className="h-4 w-4 animate-spin" aria-hidden />
            ) : (
              <Send className="h-4 w-4" aria-hidden />
            )}
            {pending ? "Отправляем…" : "Отправить"}
          </Button>
        </>
      }
    >
      <div className="space-y-4">
        <div className="space-y-2">
          <Label htmlFor="invite-first-name">Имя</Label>
          <Input
            id="invite-first-name"
            type="text"
            value={form.firstName}
            onChange={(event) =>
              onChange({
                ...form,
                firstName: event.target.value,
              })
            }
            className="h-11 rounded-xl"
            placeholder="Иван"
            autoComplete="given-name"
          />
        </div>
        <div className="space-y-2">
          <Label htmlFor="invite-email">Email</Label>
          <Input
            id="invite-email"
            type="email"
            value={form.email}
            onChange={(event) =>
              onChange({
                ...form,
                email: event.target.value,
              })
            }
            className="h-11 rounded-xl"
            placeholder="name@example.com"
            autoComplete="email"
          />
        </div>
        <div className="space-y-2">
          <Label htmlFor="invite-role">Роль</Label>
          <select
            id="invite-role"
            className="input h-11 w-full rounded-xl border border-border bg-background px-3 text-sm"
            value={form.role}
            onChange={(event) =>
              onChange({
                ...form,
                role: event.target.value as BusinessRole,
              })
            }
          >
            {grantable.map((role) => (
              <option key={role} value={role}>
                {roleLabel(role, locale)}
              </option>
            ))}
          </select>
        </div>
        <div className="space-y-2">
          <Label htmlFor="invite-message">Личное сообщение</Label>
          <textarea
            id="invite-message"
            className="input min-h-[96px] w-full rounded-xl border border-border bg-background px-3 py-2 text-sm"
            value={form.personalMessage}
            onChange={(event) =>
              onChange({
                ...form,
                personalMessage: event.target.value,
              })
            }
            rows={3}
            placeholder="Необязательно"
          />
        </div>
        {error ? <p className="m-0 text-sm text-destructive">{error}</p> : null}
      </div>
    </FormDialog>
  );
}

export function EditStaffRoleDialog({
  member,
  role,
  grantable,
  pending,
  error,
  onClose,
  onRoleChange,
  onSubmit,
}: {
  member: Member | null;
  role: BusinessRole;
  grantable: BusinessRole[];
  pending: boolean;
  error: string;
  onClose: () => void;
  onRoleChange: (role: BusinessRole) => void;
  onSubmit: () => void;
}) {
  const { locale } = useLocale();

  return (
    <FormDialog
      open={!!member}
      onClose={() => {
        if (pending) return;
        onClose();
      }}
      title="Изменить роль"
      description={
        member
          ? `Новая роль для ${member.displayName || member.email}`
          : undefined
      }
      footer={
        <>
          <Button
            type="button"
            variant="outline"
            className="h-10 w-auto"
            onClick={onClose}
            disabled={pending}
          >
            Отмена
          </Button>
          <Button
            type="button"
            className="h-10 w-auto"
            disabled={pending || !member}
            onClick={onSubmit}
          >
            {pending ? "Сохраняем…" : "Сохранить"}
          </Button>
        </>
      }
    >
      <div className="space-y-2">
        <Label htmlFor="edit-role">Роль</Label>
        <select
          id="edit-role"
          className="input h-11 w-full rounded-xl border border-border bg-background px-3 text-sm"
          value={role}
          onChange={(event) =>
            onRoleChange(event.target.value as BusinessRole)
          }
        >
          {grantable.map((item) => (
            <option key={item} value={item}>
              {roleLabel(item, locale)}
            </option>
          ))}
        </select>
        {error ? <p className="m-0 text-sm text-destructive">{error}</p> : null}
      </div>
    </FormDialog>
  );
}

export function StaffConfirmDialog({
  confirm,
  busy,
  onClose,
  onConfirm,
}: {
  confirm: ConfirmKind | null;
  busy: boolean;
  onClose: () => void;
  onConfirm: () => void;
}) {
  const confirmCopy =
    confirm?.type === "disable"
      ? {
          title: "Отключить доступ?",
          description: `${confirm.member.displayName || confirm.member.email} больше не сможет работать с этим бизнесом, пока доступ не включат снова.`,
          confirmLabel: "Отключить",
          destructive: true,
        }
      : confirm?.type === "enable"
        ? {
            title: "Включить доступ?",
            description: `Восстановить доступ для ${confirm.member.displayName || confirm.member.email}.`,
            confirmLabel: "Включить",
            destructive: false,
          }
        : confirm?.type === "remove"
          ? {
              title: "Удалить сотрудника?",
              description: `${confirm.member.displayName || confirm.member.email} будет удалён из команды. Это действие нельзя отменить.`,
              confirmLabel: "Удалить",
              destructive: true,
            }
          : confirm?.type === "revoke"
            ? {
                title: "Отозвать приглашение?",
                description: `Приглашение для ${confirm.invitation.email} будет отозвано.`,
                confirmLabel: "Отозвать",
                destructive: true,
              }
            : null;

  if (!confirmCopy) return null;

  return (
    <ConfirmActionDialog
      open={!!confirm}
      onClose={() => {
        if (busy) return;
        onClose();
      }}
      onConfirm={onConfirm}
      title={confirmCopy.title}
      description={confirmCopy.description}
      confirmLabel={confirmCopy.confirmLabel}
      busy={busy}
      destructive={confirmCopy.destructive}
    />
  );
}
