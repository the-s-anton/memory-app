import { Info } from "lucide-react";
import { type ReactNode, useState } from "react";
import { Popover, PopoverContent, PopoverTrigger } from "@/components/ui/popover";

// A quiet explanation beside a number or chart title: an info icon that opens on hover with a
// mouse, and on tap or keyboard everywhere, so the page itself stays free of explanatory text.
export function InfoTip({ label, children }: { label: string; children: ReactNode }) {
  const [open, setOpen] = useState(false);
  const hover = (next: boolean) => (event: React.PointerEvent) => {
    if (event.pointerType === "mouse") setOpen(next);
  };

  return (
    <Popover open={open} onOpenChange={setOpen}>
      <PopoverTrigger
        aria-label={`About ${label}`}
        onPointerEnter={hover(true)}
        onPointerLeave={hover(false)}
        className="inline-flex size-5 shrink-0 items-center justify-center rounded-full align-middle text-muted-foreground outline-none hover:text-foreground focus-visible:ring-3 focus-visible:ring-ring/50"
      >
        <Info className="size-3.5" />
      </PopoverTrigger>
      <PopoverContent
        side="top"
        className="w-64 p-3 text-sm text-pretty"
        onOpenAutoFocus={(event) => event.preventDefault()}
        onPointerEnter={hover(true)}
        onPointerLeave={hover(false)}
      >
        {children}
      </PopoverContent>
    </Popover>
  );
}
