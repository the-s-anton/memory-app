import { Link, usePage } from "@inertiajs/react";
import type { ReactNode } from "react";
import { PageBody, PageHeader } from "@/components/app/page";
import { Button } from "@/components/ui/button";
import { Tabs, TabsList, TabsTrigger } from "@/components/ui/tabs";
import { AppLayout } from "@/layouts/app-layout";
import { cn } from "@/lib/utils";
import type { SettingsProps } from "@/types";

// Settings for one account and the person: a section navigation (line tabs on a phone, a list
// beside the section from desktop width) and one section's content in a single column.
export function SettingsLayout({
  title,
  description,
  children,
}: {
  title: string;
  description: string;
  children: ReactNode;
}) {
  const { props, url } = usePage<SettingsProps>();
  const path = url.split(/[?#]/)[0] ?? url;
  const sections = props.sections;
  const current = sections.find((section) => section.path === path)?.path ?? path;
  const settingsPath = sections[0]?.path ?? path;

  return (
    <AppLayout
      title={`${title} settings`}
      breadcrumbs={[{ label: "Settings", path: settingsPath }, { label: title }]}
    >
      <PageBody className="max-w-5xl">
        <PageHeader title="Settings" />
        <div className="flex flex-col gap-6 lg:flex-row lg:gap-10">
          <nav aria-label="Settings sections" className="lg:w-48 lg:shrink-0">
            <Tabs value={current} className="lg:hidden">
              <TabsList
                variant="line"
                className="scrollbar-none w-full justify-start overflow-x-auto"
              >
                {sections.map((section) => (
                  <TabsTrigger
                    key={section.path}
                    value={section.path}
                    className="flex-none"
                    asChild
                  >
                    <Link href={section.path} preserveScroll>
                      {section.label}
                    </Link>
                  </TabsTrigger>
                ))}
              </TabsList>
            </Tabs>
            <ul className="hidden flex-col gap-1 lg:flex">
              {sections.map((section) => (
                <li key={section.path}>
                  <Button
                    variant="ghost"
                    asChild
                    className={cn(
                      "w-full justify-start",
                      section.path === current && "bg-muted hover:bg-muted",
                    )}
                  >
                    <Link
                      href={section.path}
                      aria-current={section.path === current ? "page" : undefined}
                    >
                      {section.label}
                    </Link>
                  </Button>
                </li>
              ))}
            </ul>
          </nav>
          <section className="flex min-w-0 flex-1 flex-col gap-4 md:gap-6 lg:max-w-2xl">
            <div className="space-y-1">
              <h2 className="text-lg font-semibold tracking-tight">{title}</h2>
              <p className="text-sm text-muted-foreground text-pretty">{description}</p>
            </div>
            {children}
          </section>
        </div>
      </PageBody>
    </AppLayout>
  );
}
