import { Check, ChevronDown, Copy } from "lucide-react";
import { Button } from "@/components/ui/button";
import {
  Card,
  CardAction,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { Collapsible, CollapsibleContent, CollapsibleTrigger } from "@/components/ui/collapsible";
import {
  InputGroup,
  InputGroupAddon,
  InputGroupButton,
  InputGroupInput,
  InputGroupTextarea,
} from "@/components/ui/input-group";
import { Label } from "@/components/ui/label";
import { useCopy } from "@/hooks/use-copy";
import type { Prompt } from "@/types";

// Onboarding is one prompt: pasted into Claude, ChatGPT or a coding agent, it adds the connector
// and teaches the assistant when to search and what to save.
export function CopyPromptCard({ prompt, accountName }: { prompt: Prompt; accountName: string }) {
  const [copied, copy] = useCopy();

  return (
    <Card id="connect-assistant" className="scroll-mt-20">
      <CardHeader>
        <CardTitle>Connect your assistant</CardTitle>
        <CardDescription className="col-start-1">
          Paste this prompt into Claude, ChatGPT, Claude Code or another assistant. It adds the
          connector and teaches the assistant when to search memory and what to save.
        </CardDescription>
        <CardAction className="col-start-1 row-start-3 mt-2 justify-self-start sm:col-start-2 sm:row-span-2 sm:row-start-1 sm:mt-0 sm:justify-self-end">
          <Button onClick={() => copy(prompt.text)}>
            {copied ? <Check /> : <Copy />}
            {copied ? "Copied" : "Copy prompt"}
          </Button>
        </CardAction>
      </CardHeader>
      <CardContent className="flex flex-col gap-4">
        <Collapsible>
          <CollapsibleTrigger asChild>
            <Button variant="ghost" size="sm" className="group -ml-2 text-muted-foreground">
              Show the prompt
              <ChevronDown className="transition-transform group-data-[state=open]:rotate-180" />
            </Button>
          </CollapsibleTrigger>
          <CollapsibleContent className="pt-2">
            <Label htmlFor="assistant-prompt" className="sr-only">
              Prompt for your assistant
            </Label>
            <InputGroup>
              <InputGroupTextarea
                id="assistant-prompt"
                readOnly
                rows={9}
                value={prompt.text}
                className="font-mono text-xs"
              />
            </InputGroup>
          </CollapsibleContent>
        </Collapsible>
        <ConnectorUrl
          id="connector-url"
          label="Or add the connector yourself"
          url={prompt.mcp_url}
        />
        <Collapsible>
          <CollapsibleTrigger asChild>
            <Button variant="ghost" size="sm" className="group -ml-2 text-muted-foreground">
              Connect {accountName} only
              <ChevronDown className="transition-transform group-data-[state=open]:rotate-180" />
            </Button>
          </CollapsibleTrigger>
          <CollapsibleContent className="pt-2">
            <ConnectorUrl
              id="account-connector-url"
              label={`This URL reaches ${accountName} and none of your other accounts`}
              url={prompt.account_mcp_url}
            />
          </CollapsibleContent>
        </Collapsible>
      </CardContent>
    </Card>
  );
}

function ConnectorUrl({ id, label, url }: { id: string; label: string; url: string }) {
  const [copied, copy] = useCopy();

  return (
    <div className="flex flex-col gap-2">
      <Label htmlFor={id} className="text-muted-foreground">
        {label}
      </Label>
      <InputGroup>
        <InputGroupInput id={id} readOnly value={url} className="font-mono text-xs" />
        <InputGroupAddon align="inline-end">
          <InputGroupButton size="icon-xs" aria-label="Copy URL" onClick={() => copy(url)}>
            {copied ? <Check /> : <Copy />}
          </InputGroupButton>
        </InputGroupAddon>
      </InputGroup>
    </div>
  );
}
