import { Form, Link, usePage } from "@inertiajs/react";
import { Check, Eye, Plus, Search } from "lucide-react";
import { type ReactNode, useState } from "react";
import { PageBody, PageHeader } from "@/components/app/page";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
  DialogTrigger,
} from "@/components/ui/dialog";
import { Empty, EmptyDescription, EmptyHeader, EmptyTitle } from "@/components/ui/empty";
import { InputGroup, InputGroupAddon, InputGroupInput } from "@/components/ui/input-group";
import {
  Item,
  ItemActions,
  ItemContent,
  ItemDescription,
  ItemGroup,
  ItemTitle,
} from "@/components/ui/item";
import { Label } from "@/components/ui/label";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import { Tabs, TabsList, TabsTrigger } from "@/components/ui/tabs";
import { AppLayout } from "@/layouts/app-layout";
import type { LibrarySkill, SharedProps, SkillCategory, SkillItem } from "@/types";

interface Props extends SharedProps {
  skills: SkillItem[];
  library: LibrarySkill[];
  categories: SkillCategory[];
  limit: number;
}

const ALL = "all";

interface Filterable {
  name: string;
  description: string;
  category: string;
}

function matches(skill: Filterable, query: string, category: string): boolean {
  if (category !== ALL && skill.category !== category) return false;
  const words = query.toLowerCase().split(/\s+/).filter(Boolean);
  const text = `${skill.name} ${skill.description} ${skill.category}`.toLowerCase();
  return words.every((word) => text.includes(word));
}

// The account's skills and the starter library, filtered in place by words and category.
export default function SkillsIndex() {
  const { props } = usePage<Props>();
  const [query, setQuery] = useState("");
  const [category, setCategory] = useState(ALL);
  const skills = props.skills.filter((skill) => matches(skill, query, category));
  const library = props.library.filter((entry) => matches(entry, query, category));
  const full = props.skills.length >= props.limit;

  return (
    <AppLayout title="Skills" breadcrumbs={[{ label: "Skills" }]}>
      <PageBody>
        <PageHeader
          title="Skills"
          description="Steps your assistants follow for tasks like reviewing a pull request or preparing a sales call. Everyone in this account shares them; assistants load one only when a task needs it."
        />

        <div className="flex flex-col gap-3">
          <Label htmlFor="skill-search" className="sr-only">
            Search skills
          </Label>
          <InputGroup className="h-10">
            <InputGroupAddon>
              <Search />
            </InputGroupAddon>
            <InputGroupInput
              id="skill-search"
              type="search"
              value={query}
              onChange={(event) => setQuery(event.target.value)}
              placeholder="Search skills"
            />
          </InputGroup>
          <CategoryFilter categories={props.categories} value={category} onChange={setCategory} />
        </div>

        <section aria-labelledby="account-skills" className="flex flex-col gap-3">
          <SectionHeading id="account-skills" title="In this account">
            <span className="text-sm text-muted-foreground tabular-nums">
              {props.skills.length} of {props.limit}
            </span>
          </SectionHeading>
          {skills.length > 0 ? (
            <ItemGroup id="skills" className="gap-2">
              {skills.map((skill) => (
                <Item key={skill.name} variant="outline" asChild>
                  <Link href={skill.path}>
                    <ItemContent>
                      <ItemTitle className="font-mono">{skill.name}</ItemTitle>
                      <ItemDescription>{skill.description}</ItemDescription>
                    </ItemContent>
                    <ItemActions className="hidden sm:flex">
                      <Badge variant="outline">{skill.category_label}</Badge>
                    </ItemActions>
                  </Link>
                </Item>
              ))}
            </ItemGroup>
          ) : (
            <Empty className="border border-dashed">
              <EmptyHeader>
                <EmptyTitle>
                  {props.skills.length > 0 ? "No skills match" : "No skills yet"}
                </EmptyTitle>
                <EmptyDescription>
                  {props.skills.length > 0
                    ? "Try other words or another category."
                    : "Add one from the library below, or ask your assistant to save the steps it just followed as a skill."}
                </EmptyDescription>
              </EmptyHeader>
            </Empty>
          )}
        </section>

        <section aria-labelledby="library-skills" className="flex flex-col gap-3">
          <SectionHeading id="library-skills" title="Library">
            <span className="text-sm text-muted-foreground">
              Each one checks this account's memory for your team's own way first.
            </span>
          </SectionHeading>
          {library.length > 0 ? (
            <ItemGroup id="library" className="gap-2">
              {library.map((entry) => (
                <LibraryItem key={entry.name} entry={entry} full={full} />
              ))}
            </ItemGroup>
          ) : (
            <Empty className="border border-dashed">
              <EmptyHeader>
                <EmptyTitle>No library skills match</EmptyTitle>
                <EmptyDescription>Try other words or another category.</EmptyDescription>
              </EmptyHeader>
            </Empty>
          )}
        </section>
      </PageBody>
    </AppLayout>
  );
}

// Tabs where they fit, a select on phones.
function CategoryFilter({
  categories,
  value,
  onChange,
}: {
  categories: SkillCategory[];
  value: string;
  onChange: (value: string) => void;
}) {
  return (
    <>
      <Tabs value={value} onValueChange={onChange} className="hidden sm:flex">
        <TabsList aria-label="Category">
          {categories.map((choice) => (
            <TabsTrigger key={choice.value ?? ALL} value={choice.value ?? ALL}>
              {choice.label}
            </TabsTrigger>
          ))}
        </TabsList>
      </Tabs>
      <div className="sm:hidden">
        <Label htmlFor="skill-category" className="sr-only">
          Category
        </Label>
        <Select value={value} onValueChange={onChange}>
          <SelectTrigger id="skill-category" className="w-full">
            <SelectValue />
          </SelectTrigger>
          <SelectContent>
            {categories.map((choice) => (
              <SelectItem key={choice.value ?? ALL} value={choice.value ?? ALL}>
                {choice.label}
              </SelectItem>
            ))}
          </SelectContent>
        </Select>
      </div>
    </>
  );
}

function SectionHeading({
  id,
  title,
  children,
}: {
  id: string;
  title: string;
  children?: ReactNode;
}) {
  return (
    <div className="flex flex-col gap-1 sm:flex-row sm:items-baseline sm:justify-between">
      <h2 id={id} className="text-lg font-semibold tracking-tight">
        {title}
      </h2>
      {children}
    </div>
  );
}

function LibraryItem({ entry, full }: { entry: LibrarySkill; full: boolean }) {
  return (
    <Item variant="outline">
      <ItemContent className="basis-full sm:basis-0">
        <div className="flex flex-wrap items-center gap-2">
          <ItemTitle className="font-mono">{entry.name}</ItemTitle>
          <Badge variant="outline">{entry.category_label}</Badge>
        </div>
        <ItemDescription className="line-clamp-3">{entry.description}</ItemDescription>
      </ItemContent>
      <ItemActions>
        <PreviewDialog entry={entry} full={full} />
        <AddAction entry={entry} full={full} />
      </ItemActions>
    </Item>
  );
}

function AddAction({ entry, full }: { entry: LibrarySkill; full: boolean }) {
  if (entry.added && entry.path) {
    return (
      <Button variant="secondary" size="sm" asChild>
        <Link href={entry.path}>
          <Check />
          Added
        </Link>
      </Button>
    );
  }

  return (
    <Form action={entry.add_path} method="post">
      {({ processing }) => (
        <>
          <input type="hidden" name="library_name" value={entry.name} />
          <Button type="submit" size="sm" disabled={processing || full}>
            <Plus />
            Add to account
          </Button>
        </>
      )}
    </Form>
  );
}

function PreviewDialog({ entry, full }: { entry: LibrarySkill; full: boolean }) {
  return (
    <Dialog>
      <DialogTrigger asChild>
        <Button variant="outline" size="sm">
          <Eye />
          Preview
        </Button>
      </DialogTrigger>
      <DialogContent className="flex max-h-11/12 flex-col gap-0 p-0 sm:max-w-2xl">
        <DialogHeader className="border-b p-4 sm:p-6">
          <DialogTitle className="font-mono">{entry.name}</DialogTitle>
          <DialogDescription>{entry.description}</DialogDescription>
        </DialogHeader>
        <div className="min-h-0 flex-1 overflow-y-auto p-4 sm:p-6">
          <article
            className="memory-content memory-content-compact"
            // biome-ignore lint/security/noDangerouslySetInnerHtml: rendered by Commonmarker and sanitized on the server.
            dangerouslySetInnerHTML={{ __html: entry.content_html }}
          />
        </div>
        <DialogFooter className="border-t p-4 sm:px-6">
          <AddAction entry={entry} full={full} />
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
