// The short map of the site for language models and agents. The content lives in src/discovery/llms.ts.
import type { APIRoute } from "astro";
import { llmsTxt } from "../discovery/llms";

export const GET: APIRoute = () =>
  new Response(llmsTxt(), { headers: { "Content-Type": "text/plain; charset=utf-8" } });
