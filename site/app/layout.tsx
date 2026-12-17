import type { Metadata } from "next";
import { Footer } from "@/components/Footer";
import { Frame } from "@/components/Frame";
import "./globals.css";

export const metadata: Metadata = {
  title: {
    default: "Daybook — Homework, grades, and your schedule",
    template: "%s — Daybook",
  },
  description:
    "Daybook is a Canvas homework, grades, and schedule app for Mac and iPhone. Download it for macOS 14 or newer.",
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" data-scroll-behavior="smooth">
      <body>
        <a className="skip" href="#content">
          Skip to content
        </a>
        <Frame>
          <main id="content">{children}</main>
          <Footer />
        </Frame>
      </body>
    </html>
  );
}
