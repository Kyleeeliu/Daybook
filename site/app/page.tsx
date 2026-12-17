import Link from "next/link";
import { AppWindow } from "@/components/AppWindow";
import { DownloadButton } from "@/components/DownloadButton";
import { features } from "@/lib/content";

export default function HomePage() {
  return (
    <>
      <section className="section intro">
        <div className="wrap hero">
          <div>
            <p className="eyebrow ink">Canvas · Mac and iPhone</p>
            <h1>A calmer place for the school day.</h1>
            <p className="lede dark">
              Daybook puts homework, grades, and your class schedule together. It reads your Canvas account and the calendars already on your Mac or iPhone.
            </p>
            <div className="hero-actions">
              <DownloadButton />
              <Link className="text-link" href="/features">
                See what’s inside
              </Link>
            </div>
          </div>
          <AppWindow />
        </div>
      </section>

      <section className="section">
        <div className="wrap">
          <div className="section-head">
            <p className="eyebrow ink">Where you start</p>
            <h2>The school day, in one place.</h2>
          </div>
          <div className="feature-grid">
            {features.map((feature) => (
              <article key={feature.id} className="feature-card" id={feature.id}>
                <p className={`pill ${feature.tint}`}>
                  {feature.title}
                  {"badge" in feature ? <span>{feature.badge}</span> : null}
                </p>
                <h3>{feature.summary}</h3>
                <p>{feature.body}</p>
              </article>
            ))}
          </div>
        </div>
      </section>

      <section className="section tight">
        <div className="wrap split">
          <div>
            <p className="eyebrow ink">Grades</p>
            <h2>One GPA, with each class’s own scale.</h2>
            <p className="prose">
              Canvas can give every class a different grade boundary. Daybook reads that scale, so the letter on a card matches the class. A class with no posted grade can show an estimate from its assignment groups, including weights and drop rules. A switch decides whether those estimates count toward your GPA.
            </p>
            <p className="prose">
              The total is unweighted: every class counts equally. Treat it as a guide. Your school may hide totals, weight classes by credits, or convert mastery scores differently.
            </p>
            <Link className="text-link dark" href="/features#grades">
              How grades are counted
            </Link>
          </div>
          <figure className="grade-card">
            <figcaption>Example</figcaption>
            <ul>
              <li>
                <i className="dot moss" />
                <span>Biology</span>
                <b>A</b>
                <em>94%</em>
              </li>
              <li>
                <i className="dot gold" />
                <span>History</span>
                <b>B+</b>
                <em>88%</em>
              </li>
              <li>
                <i className="dot slate" />
                <span>Spanish</span>
                <b>A−</b>
                <em>★ 91%</em>
              </li>
            </ul>
            <p className="gpa">
              <span>GPA</span>
              <strong>3.62</strong>
            </p>
          </figure>
        </div>
      </section>

      <section className="section">
        <div className="wrap">
          <div className="section-head">
            <p className="eyebrow ink">Getting started</p>
            <h2>Three steps, then you’re in.</h2>
          </div>
          <ol className="steps">
            <li>
              <span className="n">1</span>
              <div>
                <h3>Create an account</h3>
                <p>Enter your name, email, and a password of at least 8 characters, or continue with Google.</p>
              </div>
            </li>
            <li>
              <span className="n">2</span>
              <div>
                <h3>Connect Canvas</h3>
                <p>
                  Add your school’s address, such as <code>yourschool.instructure.com</code>, and a token from Canvas → Account → Settings → New Access Token.
                </p>
              </div>
            </li>
            <li>
              <span className="n">3</span>
              <div>
                <h3>Allow your calendar</h3>
                <p>Daybook can then sit each class next to your homework. You can skip this and turn it on later from Schedule.</p>
              </div>
            </li>
          </ol>
        </div>
      </section>

      <section className="section tight">
        <div className="wrap device-grid">
          <article className="device">
            <p className="eyebrow ink">Mac</p>
            <h2>Download and open it.</h2>
            <p>macOS 14 or newer. Unzip Daybook, move it to Applications, then right-click and choose Open the first time. The app is not from the App Store, so macOS asks once.</p>
            <Link className="text-link dark" href="/download">
              Mac install steps
            </Link>
          </article>
          <article className="device">
            <p className="eyebrow ink">iPhone</p>
            <h2>Run it from Xcode.</h2>
            <p>iOS 17 or newer. There is no App Store build yet. A free Apple ID can install Daybook on your own phone. That kind of install stops opening after 7 days, until you run it from Xcode again.</p>
            <Link className="text-link dark" href="/download#iphone">
              iPhone install steps
            </Link>
          </article>
        </div>
      </section>

      <section className="closing">
        <div className="wrap closing-inner">
          <div>
            <h2>Download Daybook for Mac.</h2>
            <p>Create your account in the app, then add your school’s Canvas token.</p>
          </div>
          <DownloadButton />
        </div>
      </section>
    </>
  );
}
