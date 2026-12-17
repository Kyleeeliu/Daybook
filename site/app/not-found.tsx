import type { Metadata } from "next";
import Link from "next/link";

export const metadata: Metadata = { title: "Page not found" };

export default function NotFound() {
  return (
    <article className="page">
      <header className="page-intro wrap">
        <p className="eyebrow ink">404</p>
        <h1>That page isn’t here.</h1>
        <p>
          <Link className="text-link dark" href="/">
            Back to Daybook
          </Link>
        </p>
      </header>
    </article>
  );
}
