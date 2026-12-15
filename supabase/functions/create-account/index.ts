import "jsr:@supabase/functions-js/edge-runtime.d.ts"

// Creates a confirmed account without sending mail. The built-in Supabase
// mailer only allows a couple of messages an hour, which blocked sign-up.

const json = (body: Record<string, string | boolean>, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  })

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return json({ message: "Couldn't create the account. Try again." }, 405)

  let payload: { email?: string; password?: string; name?: string }
  try {
    payload = await req.json()
  } catch {
    return json({ message: "Enter your name, email, and password." }, 400)
  }

  const email = (payload.email ?? "").trim().toLowerCase()
  const password = payload.password ?? ""
  const name = (payload.name ?? "").trim()

  if (!name || name.length > 80) return json({ message: "Enter your name." }, 400)
  if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) {
    return json({ message: "Enter the email you want for this account." }, 400)
  }
  if (password.length < 8) return json({ message: "Use a password of at least 8 characters." }, 400)

  const url = Deno.env.get("SUPABASE_URL")
  const serviceRole = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")
  if (!url || !serviceRole) return json({ message: "Couldn't create the account. Try again." }, 500)

  const created = await fetch(`${url}/auth/v1/admin/users`, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${serviceRole}`,
      apikey: serviceRole,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      email,
      password,
      email_confirm: true,
      user_metadata: { display_name: name },
    }),
  })

  if (created.ok) return json({ ok: true })

  const errorBody = await created.json().catch(() => ({}))
  const code = String(errorBody.error_code ?? errorBody.code ?? "").toLowerCase()
  const message = String(errorBody.msg ?? errorBody.message ?? "")
  if (
    code.includes("email_exists") ||
    code.includes("user_already_exists") ||
    message.toLowerCase().includes("already")
  ) {
    return json({ message: "That email already has an account. Sign in instead." }, 409)
  }
  if (message.toLowerCase().includes("password")) return json({ message }, 400)
  return json({ message: "Couldn't create the account. Try again." }, 400)
})
