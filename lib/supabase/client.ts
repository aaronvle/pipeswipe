import { createBrowserClient } from "@supabase/ssr";
import {
  readProcessSupabasePublicEnv,
  readSupabasePublicEnv,
  type SupabasePublicEnv,
} from "./env";

export function createClient(
  env: SupabasePublicEnv = readProcessSupabasePublicEnv(),
) {
  const { url, anonKey } = readSupabasePublicEnv(env);

  return createBrowserClient(url, anonKey);
}
