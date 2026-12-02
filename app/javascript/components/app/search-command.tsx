import { router } from "@inertiajs/react";
import { FileText, ListChecks, Search } from "lucide-react";
import { useEffect, useState } from "react";
import {
  Command,
  CommandEmpty,
  CommandGroup,
  CommandInput,
  CommandItem,
  CommandList,
} from "@/components/ui/command";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Kbd } from "@/components/ui/kbd";
import {
  SidebarMenu,
  SidebarMenuButton,
  SidebarMenuItem,
  useSidebar,
} from "@/components/ui/sidebar";
import { Spinner } from "@/components/ui/spinner";
import type { MemoryItem, SkillSuggestion } from "@/types";

// Wait this long after the last keystroke before asking for suggestions.
const TYPING_DELAY_MS = 120;

function withQuery(path: string, query: string): string {
  const url = new URL(path, window.location.origin);
  if (query) url.searchParams.set("q", query);
  return url.pathname + url.search;
}

// The page and skill suggestions for a query (recently updated pages when it is empty), newest
// request wins.
function useSuggestions(path: string, query: string, enabled: boolean) {
  const [pages, setPages] = useState<MemoryItem[] | null>(null);
  const [skills, setSkills] = useState<SkillSuggestion[]>([]);
  const [loading, setLoading] = useState(false);

  useEffect(() => {
    if (!enabled) return;
    const controller = new AbortController();
    setLoading(true);
    const timer = setTimeout(async () => {
      try {
        const response = await fetch(withQuery(path, query.trim()), {
          headers: { Accept: "application/json" },
          signal: controller.signal,
        });
        if (!response.ok) throw new Error(`Suggestions failed: ${response.status}`);
        const body = (await response.json()) as {
          pages: MemoryItem[];
          skills: SkillSuggestion[];
        };
        setPages(body.pages);
        setSkills(body.skills);
      } catch (error) {
        if ((error as Error).name !== "AbortError") {
          setPages([]);
          setSkills([]);
        }
      } finally {
        if (!controller.signal.aborted) setLoading(false);
      }
    }, TYPING_DELAY_MS);

    return () => {
      clearTimeout(timer);
      controller.abort();
    };
  }, [path, query, enabled]);

  return { pages, skills, loading };
}

// Search from the sidebar: a button (or ⌘K / Ctrl+K anywhere) opens the design system's command
// dialog. Typing suggests pages and skills by name and words; Enter on the last row runs the full
// search of pages.
export function SearchCommand({
  suggestionsPath,
  searchPath,
}: {
  suggestionsPath: string;
  searchPath: string;
}) {
  const [open, setOpen] = useState(false);
  const [query, setQuery] = useState("");
  const { pages, skills, loading } = useSuggestions(suggestionsPath, query, open);
  const { setOpenMobile } = useSidebar();
  const trimmed = query.trim();

  useEffect(() => {
    function onKeyDown(event: KeyboardEvent) {
      if (event.key.toLowerCase() === "k" && (event.metaKey || event.ctrlKey)) {
        event.preventDefault();
        setOpen((current) => !current);
      }
    }
    document.addEventListener("keydown", onKeyDown);
    return () => document.removeEventListener("keydown", onKeyDown);
  }, []);

  function visit(path: string) {
    setOpen(false);
    setOpenMobile(false);
    setQuery("");
    router.visit(path);
  }

  return (
    <>
      <SidebarMenu>
        <SidebarMenuItem>
          <SidebarMenuButton
            tooltip="Search"
            onClick={() => setOpen(true)}
            className="border bg-background text-muted-foreground shadow-xs group-data-[collapsible=icon]:border-0 group-data-[collapsible=icon]:bg-transparent group-data-[collapsible=icon]:shadow-none"
          >
            <Search />
            <span>Search memory</span>
            <Kbd className="ml-auto group-data-[collapsible=icon]:hidden">⌘K</Kbd>
          </SidebarMenuButton>
        </SidebarMenuItem>
      </SidebarMenu>

      <Dialog open={open} onOpenChange={setOpen}>
        <DialogContent
          className="top-1/6 translate-y-0 gap-0 overflow-hidden p-0 sm:max-w-2xl"
          showCloseButton={false}
        >
          <DialogHeader className="sr-only">
            <DialogTitle>Search memory</DialogTitle>
            <DialogDescription>
              Find a page or a skill by its name or what it says.
            </DialogDescription>
          </DialogHeader>
          <Command
            shouldFilter={false}
            className="**:data-[slot=command-group]:p-2 **:data-[slot=command-input-wrapper]:h-14 **:data-[slot=command-input-wrapper]:px-4 **:data-[slot=command-item]:gap-3 **:data-[slot=command-item]:rounded-md **:data-[slot=command-item]:px-3 **:data-[slot=command-item]:py-2.5"
          >
            <CommandInput
              value={query}
              onValueChange={setQuery}
              placeholder="Search pages and skills…"
              aria-label="Search memory"
              className="h-14 text-base"
            />
            <CommandList id="search-suggestions" className="max-h-80 sm:max-h-112">
              {loading && pages === null ? (
                <div className="flex justify-center py-6" role="status" aria-label="Searching">
                  <Spinner />
                </div>
              ) : (
                <CommandEmpty>
                  {trimmed ? `No page or skill matches “${trimmed}”.` : "No pages yet."}
                </CommandEmpty>
              )}
              {pages && pages.length > 0 && (
                <CommandGroup heading={trimmed ? "Pages" : "Recently updated"}>
                  {pages.map((page) => (
                    <CommandItem key={page.id} value={page.id} onSelect={() => visit(page.path)}>
                      <FileText className="text-muted-foreground" />
                      <div className="min-w-0 flex-1">
                        <p className="truncate font-medium">{page.title}</p>
                        <p className="truncate text-muted-foreground">{page.summary}</p>
                      </div>
                      <span className="shrink-0 text-xs text-muted-foreground">
                        {page.kind_label}
                      </span>
                    </CommandItem>
                  ))}
                </CommandGroup>
              )}
              {trimmed && skills.length > 0 && (
                <CommandGroup heading="Skills">
                  {skills.map((skill) => (
                    <CommandItem
                      key={skill.path}
                      value={skill.path}
                      onSelect={() => visit(skill.path)}
                    >
                      <ListChecks className="text-muted-foreground" />
                      <div className="min-w-0 flex-1">
                        <p className="truncate font-medium">{skill.name}</p>
                        <p className="truncate text-muted-foreground">{skill.description}</p>
                      </div>
                      <span className="shrink-0 text-xs text-muted-foreground">
                        {skill.category_label}
                      </span>
                    </CommandItem>
                  ))}
                </CommandGroup>
              )}
              {trimmed && (
                <CommandGroup heading="Search">
                  <CommandItem
                    value="search-everything"
                    onSelect={() => visit(withQuery(searchPath, trimmed))}
                  >
                    <Search className="text-muted-foreground" />
                    <span className="truncate">Search everything for “{trimmed}”</span>
                    {loading && <Spinner className="ml-auto" />}
                  </CommandItem>
                </CommandGroup>
              )}
            </CommandList>
          </Command>
        </DialogContent>
      </Dialog>
    </>
  );
}
