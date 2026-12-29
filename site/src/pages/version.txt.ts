// Built into dist/version.txt. It names the commit the site was built from, so the live site can
// be told apart from an older deployment: the deploy job compares it with the commit on main.
// `GITHUB_SHA` is set by CI; a local build says "dev" and claims no commit.
import process from "node:process";
import type { APIRoute } from "astro";

export const GET: APIRoute = () =>
  new Response(`${process.env.GITHUB_SHA ?? "dev"}\n`, {
    headers: { "Content-Type": "text/plain; charset=utf-8" },
  });
