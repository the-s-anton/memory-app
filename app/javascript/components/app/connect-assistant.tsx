import { Check, ChevronDown, Copy, ExternalLink } from "lucide-react";
import { type ReactNode, useState } from "react";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Collapsible, CollapsibleContent, CollapsibleTrigger } from "@/components/ui/collapsible";
import {
  InputGroup,
  InputGroupAddon,
  InputGroupButton,
  InputGroupInput,
  InputGroupTextarea,
} from "@/components/ui/input-group";
import { Label } from "@/components/ui/label";
import { ToggleGroup, ToggleGroupItem } from "@/components/ui/toggle-group";
import { useCopy } from "@/hooks/use-copy";
import { cn } from "@/lib/utils";
import type { AssistantSetup } from "@/types";

const ASSISTANTS = [
  { id: "claude", label: "Claude", covers: "The Claude website, desktop app and phone app." },
  { id: "chatgpt", label: "ChatGPT", covers: "The ChatGPT website and apps." },
  {
    id: "claude-code",
    label: "Claude Code",
    covers: "In a terminal, your editor, or the Code tab of the Claude desktop app.",
  },
  { id: "codex", label: "Codex", covers: "The Codex app, command line and editor extension." },
  { id: "cursor", label: "Cursor", covers: "The Cursor editor." },
  { id: "other", label: "Other", covers: "Any assistant that can add a remote MCP server." },
] as const;

type AssistantId = (typeof ASSISTANTS)[number]["id"];

const CHOICE_KEY = "connect-assistant";

function savedChoice(): AssistantId {
  try {
    const saved = window.localStorage.getItem(CHOICE_KEY);
    return ASSISTANTS.find((assistant) => assistant.id === saved)?.id ?? "claude";
  } catch {
    return "claude";
  }
}

function saveChoice(choice: AssistantId) {
  try {
    window.localStorage.setItem(CHOICE_KEY, choice);
  } catch {
    // Remembering the choice is a convenience; private windows may refuse it.
  }
}

// Connecting an assistant, for people who have never heard of MCP: pick the app, follow its two or
// three steps (a link, a button or one command), then paste one sentence that starts the memory.
export function ConnectAssistant({
  setup,
  accountName,
}: {
  setup: AssistantSetup;
  accountName: string;
}) {
  const [choice, setChoice] = useState<AssistantId>(savedChoice);
  const assistant = ASSISTANTS.find((candidate) => candidate.id === choice);
  const label = assistant?.label ?? "";

  const choose = (value: string) => {
    const next = ASSISTANTS.find((assistant) => assistant.id === value)?.id;
    if (next) {
      setChoice(next);
      saveChoice(next);
    }
  };

  return (
    <Card id="connect-assistant" className="scroll-mt-20">
      <CardHeader>
        <CardTitle>Connect your AI assistant</CardTitle>
        <CardDescription>
          A couple of minutes, once. Your assistant then remembers across every conversation, in all
          your {setup.product_name} accounts.
        </CardDescription>
      </CardHeader>
      <CardContent>
        <ol className="flex flex-col">
          <Step number={1} title="Which assistant do you use?">
            <ToggleGroup
              type="single"
              variant="outline"
              spacing={2}
              value={choice}
              onValueChange={choose}
              aria-label="Your assistant"
              className="flex-wrap"
            >
              {ASSISTANTS.map((assistant) => (
                <ToggleGroupItem
                  key={assistant.id}
                  value={assistant.id}
                  className="data-[state=on]:border-primary data-[state=on]:bg-primary data-[state=on]:text-primary-foreground data-[state=on]:hover:bg-primary/90 data-[state=on]:hover:text-primary-foreground"
                >
                  {assistant.label}
                </ToggleGroupItem>
              ))}
            </ToggleGroup>
            <p className="text-xs text-muted-foreground">{assistant?.covers}</p>
          </Step>
          <Step
            number={2}
            title={`Add ${setup.product_name} to ${choice === "other" ? "your assistant" : label}`}
            done={setup.connected}
          >
            <Instructions choice={choice} setup={setup} accountName={accountName} />
          </Step>
          {choice !== "claude-code" && choice !== "codex" && (
            <Step number={3} title="Keep it on in every chat">
              <KeepItOn choice={choice} setup={setup} />
            </Step>
          )}
          <Step
            number={choice === "claude-code" || choice === "codex" ? 3 : 4}
            title="Start your memory"
            last
          >
            <StarterPrompt prompt={setup.prompt} />
          </Step>
        </ol>
      </CardContent>
    </Card>
  );
}

function Step({
  number,
  title,
  done = false,
  last = false,
  children,
}: {
  number: number;
  title: string;
  done?: boolean;
  last?: boolean;
  children: ReactNode;
}) {
  return (
    <li className="relative flex gap-3">
      {!last && (
        <span aria-hidden="true" className="absolute top-8 bottom-0 left-3 w-px bg-border" />
      )}
      <span
        aria-hidden="true"
        className={cn(
          "flex size-6 shrink-0 items-center justify-center rounded-full text-xs font-medium tabular-nums",
          done ? "bg-primary text-primary-foreground" : "bg-muted",
        )}
      >
        {done ? <Check className="size-3.5" /> : number}
      </span>
      <div className={cn("flex min-w-0 flex-1 flex-col gap-3", !last && "pb-8")}>
        <h3 className="pt-0.5 text-sm font-medium">
          {title}
          {done && <span className="sr-only"> (done)</span>}
        </h3>
        {children}
      </div>
    </li>
  );
}

function Instructions({
  choice,
  setup,
  accountName,
}: {
  choice: AssistantId;
  setup: AssistantSetup;
  accountName: string;
}) {
  const signIn = (
    <>
      sign in with <span className="font-medium text-foreground">{setup.email_address}</span>
    </>
  );

  switch (choice) {
    case "claude":
      return (
        <>
          <OpenButton href={setup.claude_connectors_url}>Open Claude connectors</OpenButton>
          <Substeps>
            <li>
              Choose <B>Add</B>, then <B>Add custom connector</B>.
            </li>
            <li>
              <span>
                Name it <B>{setup.product_name}</B> and paste this URL:
              </span>
              <div className="mt-2">
                <CopyField id="claude-url" label="Connector URL" value={setup.mcp_url} />
              </div>
            </li>
            <li>
              Choose <B>Add</B>, then <B>Connect</B>, and {signIn}.
            </li>
          </Substeps>
          <Note>
            Add it once and it works everywhere you use Claude: on the website, in the desktop app
            and on your phone. In the desktop app you can also add it under <B>Settings</B>, then{" "}
            <B>Connectors</B>. The free plan allows one custom connector. On a Team or Enterprise
            plan, an owner adds it first in Organization settings.
          </Note>
        </>
      );
    case "chatgpt":
      return (
        <>
          <OpenButton href={setup.chatgpt_plugins_url}>Open ChatGPT plugins</OpenButton>
          <Substeps>
            <li>
              Choose <B>+</B>, then <B>Add custom MCP server</B>.
            </li>
            <li>
              <span>
                Paste this URL and choose <B>OAuth</B>:
              </span>
              <div className="mt-2">
                <CopyField id="chatgpt-url" label="Server URL" value={setup.mcp_url} />
              </div>
            </li>
            <li>Accept the warning, create it, and {signIn}.</li>
          </Substeps>
          <Note>
            Works on the ChatGPT website. Some plans and work accounts don't offer custom servers
            yet. If you don't see the option, Claude is the easiest alternative.
          </Note>
        </>
      );
    case "claude-code":
      return (
        <>
          <p className="text-sm text-muted-foreground">
            Run this in your terminal. Then, in Claude Code, type <B>/reload-plugins</B>, then{" "}
            <B>/mcp</B>, and sign in.
          </p>
          <CopyField id="claude-code-command" label="Command" value={setup.claude_code_command} />
          <Note>
            The plugin also reminds Claude Code to check memory with every message. Or skip it: the
            prompt in step 3 has Claude Code install it for you.
          </Note>
        </>
      );
    case "codex":
      return (
        <>
          <p className="text-sm text-muted-foreground">
            Run this in your terminal. It opens your browser so you can sign in.
          </p>
          <CopyField id="codex-command" label="Command" value={setup.codex_command} />
          <Note>
            Or skip it: the prompt in step 3 has Codex run it for you and add a reminder to check
            memory with every message. When Codex asks, type <B>/hooks</B> and trust it.
          </Note>
        </>
      );
    case "cursor":
      return (
        <>
          <OpenButton href={setup.cursor_install_url} external={false}>
            Add to Cursor
          </OpenButton>
          <p className="text-sm text-muted-foreground">
            Cursor asks to install {setup.product_name}. Choose <B>Install</B>, then <B>Connect</B>,
            and {signIn}.
          </p>
          <Advanced label="Set it up by hand">
            <ConfigField setup={setup} />
          </Advanced>
        </>
      );
    case "other":
      return (
        <>
          <p className="text-sm text-muted-foreground">
            Add a remote MCP server with this URL, and {signIn} when your assistant asks. There is
            no API key.
          </p>
          <CopyField id="connector-url" label="Connector URL" value={setup.mcp_url} />
          <Advanced label="JSON config">
            <ConfigField setup={setup} />
          </Advanced>
          <Advanced label={`Connect ${accountName} only`}>
            <CopyField
              id="account-connector-url"
              label={`This URL reaches ${accountName} and none of your other accounts`}
              value={setup.account_mcp_url}
              showLabel
            />
          </Advanced>
        </>
      );
  }
}

// Standing instructions: the connector makes the tools available, these make the assistant use
// them in every new chat. Chat apps can't change their own settings, so the person pastes them.
function KeepItOn({ choice, setup }: { choice: AssistantId; setup: AssistantSetup }) {
  const where = (() => {
    switch (choice) {
      case "claude":
        return (
          <>
            <OpenButton href={setup.claude_settings_url}>Open Claude settings</OpenButton>
            <p className="text-sm text-muted-foreground">
              Paste this into the instructions field, called{" "}
              <B>What personal preferences should Claude consider in responses?</B> on some layouts,
              and save. It applies in the desktop and phone apps too.
            </p>
          </>
        );
      case "chatgpt":
        return (
          <>
            <OpenButton href={setup.chatgpt_personalization_url}>
              Open ChatGPT personalization
            </OpenButton>
            <p className="text-sm text-muted-foreground">
              Under <B>Custom instructions</B>, paste this into{" "}
              <B>Anything else ChatGPT should know about you?</B> and save.
            </p>
          </>
        );
      case "cursor":
        return (
          <p className="text-sm text-muted-foreground">
            Open <B>Cursor Settings</B>, then <B>Rules</B>, and paste this into <B>User Rules</B>.
          </p>
        );
      default:
        return (
          <p className="text-sm text-muted-foreground">
            Paste this into your assistant's custom or system instructions.
          </p>
        );
    }
  })();

  return (
    <>
      {where}
      <CopyText
        id="standing-instructions"
        label="Instructions for your assistant"
        value={setup.standing_instructions}
        rows={5}
      />
      <Note>Without this, your assistant only uses {setup.product_name} when you ask it to.</Note>
    </>
  );
}

function CopyText({
  id,
  label,
  value,
  rows,
  mono = false,
}: {
  id: string;
  label: string;
  value: string;
  rows: number;
  mono?: boolean;
}) {
  const [copied, copy] = useCopy();

  return (
    <InputGroup>
      <Label htmlFor={id} className="sr-only">
        {label}
      </Label>
      <InputGroupTextarea
        id={id}
        readOnly
        rows={rows}
        value={value}
        className={mono ? "font-mono text-xs" : "text-sm"}
      />
      <InputGroupAddon align="block-end">
        <InputGroupButton size="sm" className="ml-auto" onClick={() => copy(value)}>
          {copied ? <Check /> : <Copy />}
          {copied ? "Copied" : "Copy"}
        </InputGroupButton>
      </InputGroupAddon>
    </InputGroup>
  );
}

function StarterPrompt({ prompt }: { prompt: string }) {
  const [copied, copy] = useCopy();

  return (
    <>
      <p className="text-sm text-muted-foreground">
        Open a new chat and paste this. Your assistant asks what the memory is for, then saves your
        first pages here.
      </p>
      <Label htmlFor="assistant-prompt" className="sr-only">
        Prompt for your assistant
      </Label>
      <InputGroup>
        <InputGroupTextarea
          id="assistant-prompt"
          readOnly
          rows={3}
          value={prompt}
          className="text-sm"
        />
      </InputGroup>
      <Button className="self-start" onClick={() => copy(prompt)}>
        {copied ? <Check /> : <Copy />}
        {copied ? "Copied" : "Copy prompt"}
      </Button>
    </>
  );
}

function OpenButton({
  href,
  external = true,
  children,
}: {
  href: string;
  external?: boolean;
  children: ReactNode;
}) {
  return (
    <Button variant="outline" className="self-start" asChild>
      <a href={href} {...(external ? { target: "_blank", rel: "noreferrer" } : {})}>
        {children}
        <ExternalLink />
      </a>
    </Button>
  );
}

function Substeps({ children }: { children: ReactNode }) {
  return (
    <ol className="flex list-decimal flex-col gap-3 pl-5 text-sm text-muted-foreground marker:text-muted-foreground">
      {children}
    </ol>
  );
}

function B({ children }: { children: ReactNode }) {
  return <span className="font-medium text-foreground">{children}</span>;
}

function Note({ children }: { children: ReactNode }) {
  return <p className="text-xs text-muted-foreground text-pretty">{children}</p>;
}

function Advanced({ label, children }: { label: string; children: ReactNode }) {
  return (
    <Collapsible>
      <CollapsibleTrigger asChild>
        <Button variant="ghost" size="sm" className="group -ml-2 text-muted-foreground">
          {label}
          <ChevronDown className="transition-transform group-data-[state=open]:rotate-180" />
        </Button>
      </CollapsibleTrigger>
      <CollapsibleContent className="pt-2">{children}</CollapsibleContent>
    </Collapsible>
  );
}

function ConfigField({ setup }: { setup: AssistantSetup }) {
  return <CopyText id="json-config" label="JSON config" value={setup.json_config} rows={7} mono />;
}

function CopyField({
  id,
  label,
  value,
  showLabel = false,
}: {
  id: string;
  label: string;
  value: string;
  showLabel?: boolean;
}) {
  const [copied, copy] = useCopy();

  return (
    <div className="flex flex-col gap-2">
      <Label htmlFor={id} className={showLabel ? "text-muted-foreground" : "sr-only"}>
        {label}
      </Label>
      <InputGroup>
        <InputGroupInput id={id} readOnly value={value} className="font-mono text-xs" />
        <InputGroupAddon align="inline-end">
          <InputGroupButton size="icon-xs" aria-label={`Copy ${label}`} onClick={() => copy(value)}>
            {copied ? <Check /> : <Copy />}
          </InputGroupButton>
        </InputGroupAddon>
      </InputGroup>
    </div>
  );
}
