import { Link, usePage } from "@inertiajs/react";
import { Check, Copy } from "lucide-react";
import type { ReactNode } from "react";
import { PageBody, PageHeader } from "@/components/app/page";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import {
  Empty,
  EmptyContent,
  EmptyDescription,
  EmptyHeader,
  EmptyTitle,
} from "@/components/ui/empty";
import {
  Item,
  ItemActions,
  ItemContent,
  ItemDescription,
  ItemGroup,
  ItemTitle,
} from "@/components/ui/item";
import { useCopy } from "@/hooks/use-copy";
import { AppLayout } from "@/layouts/app-layout";
import type { SharedProps, SkillItem } from "@/types";

interface Props extends SharedProps {
  skills: SkillItem[];
  limit: number;
  copy_prompt: string;
}

// The account's skills. Finding one by name is the sidebar search's job; assistants save and
// import them over MCP, and the Copy prompt has an assistant bring over the skills it has.
export default function SkillsIndex() {
  const { props } = usePage<Props>();

  return (
    <AppLayout title="Skills" breadcrumbs={[{ label: "Skills" }]}>
      <PageBody>
        <PageHeader
          title="Skills"
          description="Steps your assistants follow for tasks like reviewing a pull request or preparing a sales call. Everyone in this account shares them; assistants load one only when a task needs it."
          actions={
            props.skills.length > 0 && (
              <CopyPromptButton prompt={props.copy_prompt} variant="outline" />
            )
          }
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
                  Copy a prompt for your assistant, and it brings over the skills it already uses.
                  You can also ask it to save the steps it just followed, or to import a skill from
                  a link.
                </EmptyDescription>
              </EmptyHeader>
              <EmptyContent>
                <CopyPromptButton prompt={props.copy_prompt} />
              </EmptyContent>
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

function CopyPromptButton({
  prompt,
  variant = "default",
}: {
  prompt: string;
  variant?: "default" | "outline";
}) {
  const [copied, copy] = useCopy();

  return (
    <Button variant={variant} onClick={() => copy(prompt)} title={prompt}>
      {copied ? <Check /> : <Copy />}
      {copied ? "Copied" : "Copy prompt"}
    </Button>
  );
}
