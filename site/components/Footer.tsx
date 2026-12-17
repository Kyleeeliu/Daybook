import Link from "next/link";
import { REPO_URL } from "@/lib/release";

export function Footer() {
  return (
    <footer className="site-footer">
      <div className="wrap footer-grid">
        <div>
          <p className="footer-name">Daybook</p>
          <p>Homework, grades, and your class schedule, together in one calm place.</p>
        </div>
        <nav aria-label="Footer">
          <Link href="/features">Features</Link>
          <Link href="/download">Download</Link>
          <Link href="/privacy">Privacy</Link>
          <a href={REPO_URL}>Source on GitHub</a>
        </nav>
        <p className="fine">
          Copyright © 2026 Kyle Liu. You may download and use Daybook for yourself. Stealing it, selling it, or labeling it as your own is not allowed.
        </p>
      </div>
    </footer>
  );
}
