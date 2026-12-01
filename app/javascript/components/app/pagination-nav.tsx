import { Link } from "@inertiajs/react";
import { ChevronLeft, ChevronRight } from "lucide-react";
import { Button } from "@/components/ui/button";
import type { Pagination } from "@/types";

// The data table's pagination from dashboard-01: page position and previous/next.
export function PaginationNav({
  pagination,
  previousLabel = "Previous",
  nextLabel = "Next",
}: {
  pagination: Pagination;
  previousLabel?: string;
  nextLabel?: string;
}) {
  if (pagination.last <= 1) return null;

  return (
    <nav aria-label="Pages" className="flex items-center justify-between gap-2">
      <p className="text-sm text-muted-foreground tabular-nums">
        Page {pagination.page} of {pagination.last}
      </p>
      <div className="flex items-center gap-2">
        <PageButton path={pagination.previous_path} label={previousLabel} rel="prev">
          <ChevronLeft />
        </PageButton>
        <PageButton path={pagination.next_path} label={nextLabel} rel="next">
          <ChevronRight />
        </PageButton>
      </div>
    </nav>
  );
}

function PageButton({
  path,
  label,
  rel,
  children,
}: {
  path: string | null;
  label: string;
  rel: string;
  children: React.ReactNode;
}) {
  if (!path) {
    return (
      <Button variant="outline" size="sm" disabled>
        {rel === "prev" && children}
        {label}
        {rel === "next" && children}
      </Button>
    );
  }

  return (
    <Button variant="outline" size="sm" asChild>
      <Link href={path} rel={rel} preserveScroll={false}>
        {rel === "prev" && children}
        {label}
        {rel === "next" && children}
      </Link>
    </Button>
  );
}
