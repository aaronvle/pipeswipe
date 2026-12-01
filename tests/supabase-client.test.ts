import { expect, test, vi } from "vitest";
import { createClient as createBrowserClient } from "../lib/supabase/client";
import { createClient as createServerClient } from "../lib/supabase/server";

vi.mock("next/headers", () => ({
  cookies: async () => ({
    getAll: () => [],
    set: () => undefined,
  }),
}));

vi.stubEnv("NEXT_PUBLIC_SUPABASE_URL", "http://127.0.0.1:54321");
vi.stubEnv("NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY", "local-publishable-key");

test("browser client is created from the public env", () => {
  const client = createBrowserClient();

  expect(typeof client.from).toBe("function");
});

test("server client is created from the public env", async () => {
  const client = await createServerClient();

  expect(typeof client.from).toBe("function");
});
