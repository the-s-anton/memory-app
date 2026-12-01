import { Link } from "@inertiajs/react";
import type { MemoryLink as MemoryLinkProps } from "@/types";

export function MemoryLink({ memory }: { memory: MemoryLinkProps }) {
  return (
    <Link href={memory.path} className="font-medium underline-offset-4 hover:underline">
      {memory.title}
    </Link>
  );
}
