"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { useEffect, useState } from "react";
import { Mark } from "./Mark";
import { DOWNLOAD_URL } from "@/lib/release";

const links = [
  { href: "/", label: "Overview" },
  { href: "/features", label: "Features" },
  { href: "/download", label: "Download" },
  { href: "/privacy", label: "Privacy" },
];

export function Frame({ children }: { children: React.ReactNode }) {
  const pathname = usePathname();
  const [open, setOpen] = useState(false);

  useEffect(() => {
    setOpen(false);
  }, [pathname]);

  return (
    <div className="shell">
      <header className="site-header">
        <div className="wrap header-bar">
          <Link href="/" className="brand">
            <Mark size={28} />
            <span>Daybook</span>
          </Link>
          <nav className="nav-desktop" aria-label="Primary">
            {links.map((link) => (
              <Link key={link.href} href={link.href} className={pathname === link.href ? "active" : undefined}>
                {link.label}
              </Link>
            ))}
          </nav>
          <a className="header-cta" href={DOWNLOAD_URL}>
            Download
          </a>
          <button
            className="menu-button"
            type="button"
            aria-expanded={open}
            aria-controls="site-menu"
            onClick={() => setOpen((value) => !value)}
          >
            {open ? "Close" : "Menu"}
          </button>
        </div>
        {open ? (
          <nav id="site-menu" className="nav-panel wrap" aria-label="Primary">
            {links.map((link) => (
              <Link key={link.href} href={link.href} className={pathname === link.href ? "active" : undefined}>
                {link.label}
              </Link>
            ))}
          </nav>
        ) : null}
      </header>
      {children}
    </div>
  );
}
