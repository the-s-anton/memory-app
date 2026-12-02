import { Link, usePage } from "@inertiajs/react";
import { Check } from "lucide-react";
import { type ReactNode, useState } from "react";
import { PageBody, PageHeader } from "@/components/app/page";
import { Badge } from "@/components/ui/badge";
import { Empty, EmptyDescription, EmptyHeader, EmptyTitle } from "@/components/ui/empty";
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
import { AppLayout } from "@/layouts/app-layout";
import type { LibrarySkill, SharedProps, SkillCategory, SkillItem } from "@/types";

interface Props extends SharedProps {
  skills: SkillItem[];
  library: LibrarySkill[];
  categories: SkillCategory[];
  limit: number;
}

const ALL = "all";

// The account's skills, then the library to add from, narrowed by one category select.
// Finding a skill by name is the sidebar search's job.
export default function SkillsIndex() {
  const { props } = usePage<Props>();
  const [category, setCategory] = useState(ALL);
  const inCategory = (skill: { category: string }) =>
    category === ALL || skill.category === category;
  const library = props.library.filter(inCategory);

  return (
    <AppLayout title="Skills" breadcrumbs={[{ label: "Skills" }]}>
      <PageBody>
        <PageHeader
          title="Skills"
          description="Steps your assistants follow for tasks like reviewing a pull request or preparing a sales call. Everyone in this account shares them; assistants load one only when a task needs it."
        />

        <section aria-labelledby="account-skills" className="flex flex-col gap-3">
          <SectionHeading id="account-skills" title="In this account">
            <span className="text-sm text-muted-foreground tabular-nums">
              {props.skills.length} of {props.limit}
            </span>
          </SectionHeading>
          {props.skills.length > 0 ? (
            <ItemGroup id="skills" className="gap-2">
              {props.skills.map((skill) => (
                <SkillRow key={skill.name} skill={skill} />
              ))}
            </ItemGroup>
          ) : (
            <Empty className="border border-dashed">
              <EmptyHeader>
                <EmptyTitle>No skills yet</EmptyTitle>
                <EmptyDescription>
                  Add one from the library below, or ask your assistant to save the steps it just
                  followed as a skill.
                </EmptyDescription>
              </EmptyHeader>
            </Empty>
          )}
        </section>

        <section aria-labelledby="library-skills" className="flex flex-col gap-3">
          <SectionHeading id="library-skills" title="Library">
            <CategorySelect categories={props.categories} value={category} onChange={setCategory} />
          </SectionHeading>
          <p className="text-sm text-muted-foreground">
            Open-source skills from Anthropic and the community, kept up to date with their
            repositories. A copy you add follows those updates until your assistant changes it.
          </p>
          {library.length > 0 ? (
            <ItemGroup id="library" className="gap-2">
              {library.map((skill) => (
                <SkillRow key={skill.name} skill={skill} added={skill.added} />
              ))}
            </ItemGroup>
          ) : (
            <Empty className="border border-dashed">
              <EmptyHeader>
                <EmptyTitle>The library is filling up</EmptyTitle>
                <EmptyDescription>
                  Skills arrive from their repositories within the hour.
                </EmptyDescription>
              </EmptyHeader>
            </Empty>
          )}
        </section>
      </PageBody>
    </AppLayout>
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
    <div className="flex items-center justify-between gap-3">
      <h2 id={id} className="text-lg font-semibold tracking-tight">
        {title}
      </h2>
      {children}
    </div>
  );
}

function SkillRow({ skill, added = false }: { skill: SkillItem | LibrarySkill; added?: boolean }) {
  return (
    <Item variant="outline" asChild>
      <Link href={skill.path}>
        <ItemContent>
          <ItemTitle className="font-mono">{skill.name}</ItemTitle>
          <ItemDescription className="line-clamp-2">{skill.description}</ItemDescription>
        </ItemContent>
        <ItemActions className="hidden sm:flex">
          {added && (
            <Badge variant="secondary">
              <Check />
              Added
            </Badge>
          )}
          <Badge variant="outline">{skill.category_label}</Badge>
        </ItemActions>
      </Link>
    </Item>
  );
}

function CategorySelect({
  categories,
  value,
  onChange,
}: {
  categories: SkillCategory[];
  value: string;
  onChange: (value: string) => void;
}) {
  return (
    <div>
      <Label htmlFor="skill-category" className="sr-only">
        Category
      </Label>
      <Select value={value} onValueChange={onChange}>
        <SelectTrigger id="skill-category" size="sm" className="w-44">
          <SelectValue />
        </SelectTrigger>
        <SelectContent>
          {categories.map((choice) => (
            <SelectItem key={choice.value ?? ALL} value={choice.value ?? ALL}>
              {choice.label}
              <span className="ml-auto text-muted-foreground tabular-nums">{choice.count}</span>
            </SelectItem>
          ))}
        </SelectContent>
      </Select>
    </div>
  );
}
