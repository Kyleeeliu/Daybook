import type { Metadata } from "next";
import Link from "next/link";
import { DownloadButton } from "@/components/DownloadButton";
import { features, scheme, shortcuts } from "@/lib/content";

export const metadata: Metadata = {
  title: "Features",
  description: "Homework, grades, course modules, and an hour-by-hour schedule for students who use Canvas.",
};

export default function FeaturesPage() {
  return (
    <article className="page">
      <header className="page-intro wrap">
        <p className="eyebrow ink">Features</p>
        <h1>What Daybook keeps in front of you.</h1>
        <p className="lede dark">
          One SwiftUI app for Mac and iPhone. A sidebar, keyboard shortcuts, and hover on Mac. A tab bar on iPhone. Light and dark mode on both.
        </p>
      </header>

      {features.map((feature) => (
        <section key={feature.id} id={feature.id} className="feature-block wrap">
          <p className={`pill ${feature.tint}`}>
            {feature.title}
            {"badge" in feature ? <span>{feature.badge}</span> : null}
          </p>
          <h2>{feature.summary}</h2>
          <p>{feature.body}</p>
          <ul>
            {feature.points.map((point) => (
              <li key={point}>{point}</li>
            ))}
          </ul>
        </section>
      ))}

      <section className="feature-block wrap" id="gpa">
        <p className="pill moss">Grading scheme</p>
        <h2>The scale Daybook starts with.</h2>
        <p>
          These points are what a letter is worth. A class’s own Canvas scale still chooses the letter when Canvas sends one. The percent cutoffs below are used only when Canvas did not send a scale. You can replace the whole table from Grades → Grading scheme. A row looks like <code>A, 94, 4.0</code>.
        </p>
        <div className="table-wrap">
          <table>
            <thead>
              <tr>
                <th>Letter</th>
                <th>Points</th>
              </tr>
            </thead>
            <tbody>
              {scheme.map(([letter, points]) => (
                <tr key={letter}>
                  <td>{letter}</td>
                  <td>{points}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
        <p className="note">
          Mastery classes can skip this table. Their 0–4 outcome average is the GPA when the class is counted as mastery. The letter on that card still comes from the percentage looked up on the class’s scale, so it can differ slightly from the points.
        </p>
      </section>

      <section className="feature-block wrap">
        <p className="pill slate">Mac</p>
        <h2>Keyboard shortcuts.</h2>
        <div className="table-wrap">
          <table>
            <tbody>
              {shortcuts.map(([keys, action]) => (
                <tr key={keys}>
                  <td>
                    <kbd>{keys}</kbd>
                  </td>
                  <td>{action}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </section>

      <section className="feature-block wrap">
        <p className="eyebrow ink">Good to know</p>
        <h2>Daybook shows what Canvas returns.</h2>
        <p>
          Your school may weight grades, hide totals, or use its own scale. The numbers are a guide, not an official record. If Canvas has no New Access Token button, your school has turned student tokens off and Daybook cannot connect.
        </p>
        <p>
          <Link className="text-link dark" href="/download">
            Install steps
          </Link>
        </p>
        <DownloadButton />
      </section>
    </article>
  );
}
