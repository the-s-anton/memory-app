import { Link, router } from "@inertiajs/react";
import { Badge } from "@/components/ui/badge";
import { Label } from "@/components/ui/label";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import { Tabs, TabsList, TabsTrigger } from "@/components/ui/tabs";
import type { Filter } from "@/types";

const ALL = "all";

function currentValue(filters: Filter[]): string {
  return filters.find((filter) => filter.current)?.value ?? ALL;
}

// Filters as the design system's tabs; each tab is a link to the filtered page.
export function FilterTabs({ label, filters }: { label: string; filters: Filter[] }) {
  return (
    <Tabs value={currentValue(filters)}>
      <TabsList aria-label={label} className="max-w-full justify-start overflow-x-auto">
        {filters.map((filter) => (
          <TabsTrigger key={filter.value ?? ALL} value={filter.value ?? ALL} asChild>
            <Link href={filter.path} preserveScroll>
              {filter.label}
              {filter.count !== undefined && (
                <Badge variant="secondary" className="size-5 rounded-full px-1 tabular-nums">
                  {filter.count}
                </Badge>
              )}
            </Link>
          </TabsTrigger>
        ))}
      </TabsList>
    </Tabs>
  );
}

// The same filters as a select, where tabs would not fit.
export function FilterSelect({
  id,
  label,
  filters,
}: {
  id: string;
  label: string;
  filters: Filter[];
}) {
  return (
    <div className="flex items-center gap-2">
      <Label htmlFor={id} className="sr-only">
        {label}
      </Label>
      <Select
        value={currentValue(filters)}
        onValueChange={(value) => {
          const filter = filters.find((candidate) => (candidate.value ?? ALL) === value);
          if (filter) router.visit(filter.path, { preserveScroll: true });
        }}
      >
        <SelectTrigger id={id} size="sm" className="w-44">
          <SelectValue />
        </SelectTrigger>
        <SelectContent>
          {filters.map((filter) => (
            <SelectItem key={filter.value ?? ALL} value={filter.value ?? ALL}>
              {filter.label}
            </SelectItem>
          ))}
        </SelectContent>
      </Select>
    </div>
  );
}
