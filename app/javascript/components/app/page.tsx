import type { ReactNode } from "react";
import { cn } from "@/lib/utils";

// A page's body and heading inside the shell: one column, padded for phones first.
export function PageBody({ className, children }: { className?: string; children: ReactNode }) {
  return (
    <div className={cn("flex w-full flex-col gap-4 px-4 py-4 md:gap-6 md:py-6 lg:px-6", className)}>
      {children}
    </div>
  );
}

export function PageHeader({
  title,
  description,
  actions,
  children,
}: {
  title: ReactNode;
  description?: ReactNode;
  actions?: ReactNode;
  children?: ReactNode;
}) {
  return (
    <div className="flex flex-col gap-3 sm:flex-row sm:items-start sm:justify-between sm:gap-6">
      <div className="min-w-0 space-y-1">
        <h1 className="text-2xl font-semibold tracking-tight text-balance">{title}</h1>
        {description && <p className="text-sm text-muted-foreground text-pretty">{description}</p>}
        {children}
      </div>
      {actions && <div className="flex shrink-0 flex-wrap items-center gap-2">{actions}</div>}
    </div>
  );
}
