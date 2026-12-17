import type { Metadata } from "next";

export const metadata: Metadata = {
  title: "Privacy",
  description: "What Daybook stores, what stays on your device, and how the Canvas token is used.",
};

export default function PrivacyPage() {
  return (
    <article className="page">
      <header className="page-intro wrap narrow">
        <p className="eyebrow ink">Privacy</p>
        <h1>Your token stays with your account. Your calendar stays on the device.</h1>
      </header>

      <section className="feature-block wrap narrow">
        <h2>Your Daybook account</h2>
        <p>
          You create an account with your name, email, and a password, or you continue with Google. The account stores your name, your school’s Canvas address, and your Canvas token, so a later sign-in can restore them.
        </p>
        <p>
          The token is also kept on the device, in the Keychain, or in a private Application Support file if macOS will not accept the Keychain entry. Sign out removes the token from that device. The account keeps it until you replace it.
        </p>
      </section>

      <section className="feature-block wrap narrow">
        <h2>Canvas</h2>
        <p>
          Daybook sends the token to the Canvas address you enter, over HTTPS, from the device. It also sends the token to your Daybook account so the next sign-in can restore it. The token is a password. Canvas shows it only once, and you can delete it later under Approved Integrations.
        </p>
      </section>

      <section className="feature-block wrap narrow">
        <h2>Calendar</h2>
        <p>
          Calendar events are read on the Mac or iPhone with the system calendar, and they are never uploaded. Allowing calendar access on one device does not grant it on another. You can skip the step and turn it on later from the Schedule page.
        </p>
      </section>

      <section className="feature-block wrap narrow">
        <h2>What Daybook does not do</h2>
        <p>Daybook has no analytics and no tracking. It does not sell the app or your school data. Grades are a guide calculated from what Canvas returns, not an official record.</p>
      </section>

      <section className="feature-block wrap narrow">
        <h2>Removing it</h2>
        <p>
          Sign out, then delete the app, to remove the token from the device. Delete the token in Canvas under Approved Integrations if you want Canvas to stop accepting it. To remove it from the account, replace it with a new token the next time you sign in.
        </p>
        <p className="note">Copyright © 2026 Kyle Liu.</p>
      </section>
    </article>
  );
}
