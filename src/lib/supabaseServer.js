import { createServerClient } from "@supabase/ssr";
import { createClient } from "@supabase/supabase-js";
import { cookies } from "next/headers";
import { createBearerAuthResolver } from "@/lib/bearerAuthCache.mjs";
import { selectAuthenticatedUser } from "@/lib/mutationSecurity.mjs";

export async function createSupabaseServerClient() {
  const cookieStore = await cookies();

  return createServerClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL,
    process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY,
    {
      cookies: {
        get(name) {
          return cookieStore.get(name)?.value;
        },
        set(name, value, options) {
          try {
            cookieStore.set({ name, value, ...options });
          } catch {
            // Ignore write errors in read-only contexts.
          }
        },
        remove(name, options) {
          try {
            cookieStore.set({ name, value: "", ...options });
          } catch {
            // Ignore write errors in read-only contexts.
          }
        },
      },
    }
  );
}

const supabasePublicClient = createClient(
  process.env.NEXT_PUBLIC_SUPABASE_URL,
  process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY
);

const globalForAuthCache = globalThis;

const resolveBearerUser =
  globalForAuthCache.__kiteCatatBearerAuthResolver ??
  createBearerAuthResolver({
    ttlMs: 30_000,
    verifyFn: async (token) => {
      const { data, error } = await supabasePublicClient.auth.getClaims(token);
      const claims = data?.claims;
      if (error || !claims?.sub) {
        return null;
      }
      return {
        id: claims.sub,
        email: claims.email ?? null,
        role: claims.role ?? null,
        aud: claims.aud ?? null,
        user_metadata: claims.user_metadata ?? {},
      };
    },
  });

if (process.env.NODE_ENV !== "production") {
  globalForAuthCache.__kiteCatatBearerAuthResolver = resolveBearerUser;
}

const getBearerToken = (request) => {
  const authHeader = request?.headers?.get("authorization") || request?.headers?.get("Authorization");
  if (!authHeader) return null;

  const [scheme, token] = authHeader.split(" ");
  if (scheme?.toLowerCase() !== "bearer" || !token) return null;

  return token;
};

export async function requireAuthenticatedUser(request) {
  const bearerToken = getBearerToken(request);
  if (bearerToken) {
    const bearerUser = await resolveBearerUser(bearerToken);

    if (bearerUser) {
      return { ...selectAuthenticatedUser(bearerUser, null), errorResponse: null };
    }
  }

  const supabase = await createSupabaseServerClient();
  const {
    data: { user },
    error,
  } = await supabase.auth.getUser();

  if (!error && user) {
    return { ...selectAuthenticatedUser(null, user), errorResponse: null };
  }

  return {
    user: null,
    authMethod: null,
    errorResponse: Response.json({ error: "Unauthorized" }, { status: 401 }),
  };
}
