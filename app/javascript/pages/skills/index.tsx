import { Link, usePage } from "@inertiajs/react";
import type { ReactNode } from "react";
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
import { AppLayout } from "@/layouts/app-layout";
import type { SharedProps, SkillItem } from "@/types";

interface Props extends SharedProps {
  skills: SkillItem[];
  limit: number;
}

// The account's skills. Finding one by name is the sidebar search's job; assistants save and
// import them over MCP.
export default function SkillsIndex() {
  const { props } = usePage<Props>();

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
                  Ask your assistant to save the steps it just followed as a skill, or to import one
                  from a link, such as a SKILL.md from Anthropic's or OpenAI's skills library.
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

function SkillRow({ skill }: { skill: SkillItem }) {
  return (
    <Item variant="outline" asChild>
      <Link href={skill.path}>
        <ItemContent>
          <ItemTitle className="font-mono">{skill.name}</ItemTitle>
          <ItemDescription className="line-clamp-2">{skill.description}</ItemDescription>
        </ItemContent>
        <ItemActions className="hidden sm:flex">
          <Badge variant="outline">{skill.category_label}</Badge>
        </ItemActions>
      </Link>
    </Item>
  );
}
