import { latestRelease } from "@/lib/release";

export async function DownloadButton({ tone = "ink" }: { tone?: "ink" | "light" }) {
  const release = await latestRelease();
  return (
    <a className={`download ${tone}`} href={release.url}>
      <span>
        <strong>Download for Mac</strong>
        <small>
          Daybook.app.zip · {release.version} · {release.sizeLabel}
        </small>
      </span>
      <span className="arrow" aria-hidden="true">
        <svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round">
          <path d="M8 2.5v9M4.5 8 8 11.5 11.5 8" />
        </svg>
      </span>
    </a>
  );
}
