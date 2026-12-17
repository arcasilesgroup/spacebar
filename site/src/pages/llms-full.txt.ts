// Every fact the site states, in one Markdown file for agents. The content lives in src/discovery/llms.ts.
import type { APIRoute } from "astro";
import { llmsFullTxt } from "../discovery/llms";

export const GET: APIRoute = () =>
  new Response(llmsFullTxt(), { headers: { "Content-Type": "text/plain; charset=utf-8" } });
