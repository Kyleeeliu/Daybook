export const DOWNLOAD_URL =
  "https://github.com/Kyleeeliu/Daybook/releases/latest/download/Daybook.app.zip";

export const REPO_URL = "https://github.com/Kyleeeliu/Daybook";
export const SETUP_URL = "https://github.com/Kyleeeliu/Daybook/blob/main/SETUP.md";

export type ReleaseInfo = {
  version: string;
  sizeLabel: string;
  url: string;
  publishedLabel: string;
};

const fallback: ReleaseInfo = {
  version: "Latest",
  sizeLabel: "1.4 MB",
  url: DOWNLOAD_URL,
  publishedLabel: "",
};

type GitHubAsset = { name?: string; size?: number; browser_download_url?: string };
type GitHubRelease = { tag_name?: string; published_at?: string; assets?: GitHubAsset[] };

export async function latestRelease(): Promise<ReleaseInfo> {
  try {
    const response = await fetch(
      "https://api.github.com/repos/Kyleeeliu/Daybook/releases/latest",
      {
        headers: { Accept: "application/vnd.github+json" },
        next: { revalidate: 3600 },
        signal: AbortSignal.timeout(4000),
      },
    );
    if (!response.ok) return fallback;
    const data = (await response.json()) as GitHubRelease;
    const asset = data.assets?.find((item) => item.name === "Daybook.app.zip");
    const bytes = asset?.size ?? 1_489_061;
    const sizeLabel = `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
    const publishedLabel = data.published_at
      ? new Intl.DateTimeFormat("en-US", {
          dateStyle: "long",
          timeZone: "UTC",
        }).format(new Date(data.published_at))
      : "";
    return {
      version: data.tag_name || fallback.version,
      sizeLabel,
      url: asset?.browser_download_url || DOWNLOAD_URL,
      publishedLabel,
    };
  } catch {
    return fallback;
  }
}
