import type { Metadata } from "next";
import { DownloadButton } from "@/components/DownloadButton";
import { latestRelease, REPO_URL, SETUP_URL } from "@/lib/release";

export const metadata: Metadata = {
  title: "Download",
  description: "Download Daybook for Mac, or install it on iPhone from Xcode.",
};

export default async function DownloadPage() {
  const release = await latestRelease();
  return (
    <article className="page">
      <header className="page-intro wrap">
        <p className="eyebrow ink">Mac · macOS 14 or newer</p>
        <h1>Download Daybook.</h1>
        <p className="lede dark">
          A Canvas homework, grades, and schedule app. Create an account in the app, then add your school’s Canvas token.
          {release.publishedLabel ? ` This release was published ${release.publishedLabel}.` : ""}
        </p>
        <DownloadButton />
      </header>

      <section className="feature-block wrap">
        <h2>On a Mac</h2>
        <ol className="steps">
          <li>
            <span className="n">1</span>
            <div>
              <h3>Unzip and move it</h3>
              <p>Unzip the download and move Daybook into Applications.</p>
            </div>
          </li>
          <li>
            <span className="n">2</span>
            <div>
              <h3>Open it the first time</h3>
              <p>macOS will refuse the app because it is not from the App Store. Right-click Daybook, choose Open, then choose Open again.</p>
            </div>
          </li>
          <li>
            <span className="n">3</span>
            <div>
              <h3>Create your account</h3>
              <p>Use your name, email, and a password of at least 8 characters, or continue with Google. Next you’ll add Canvas, then calendar access.</p>
            </div>
          </li>
        </ol>
      </section>

      <section className="feature-block wrap" id="canvas">
        <h2>Create a Canvas token</h2>
        <p>The token is how Daybook proves to Canvas that it is you. Treat it like a password. Canvas shows it only once.</p>
        <ol className="plain">
          <li>Log in to Canvas on the web, for example <code>https://yourschool.instructure.com</code>.</li>
          <li>Open Account, then Settings.</li>
          <li>Under Approved Integrations, choose New Access Token.</li>
          <li>Set the purpose to Daybook, generate the token, and copy it.</li>
          <li>In Daybook, enter your school’s address and paste the token.</li>
        </ol>
        <p className="note">
          Some schools hide New Access Token. If the button is missing, Daybook cannot connect to that school.
        </p>
      </section>

      <section className="feature-block wrap" id="iphone">
        <h2>On an iPhone</h2>
        <p>
          Daybook targets iOS 17 or newer. Install it from Xcode with your Apple ID. Plug in the phone, turn on Developer Mode, pick the phone as the run destination, and press Run. The first launch may need you to trust your Apple ID under Settings → General → VPN & Device Management.
        </p>
        <p>
          With a free Apple ID, apps installed this way stop opening after 7 days. Run Daybook from Xcode again to renew it. The click-by-click version is in{" "}
          <a href={SETUP_URL}>SETUP.md</a>.
        </p>
      </section>

      <section className="feature-block wrap">
        <h2>Build it yourself</h2>
        <p>Xcode has to be installed. You do not have to open the project. The first build takes a few minutes, then Daybook lands in Applications and opens.</p>
        <pre>
          <code>{`git clone ${REPO_URL}.git
cd Daybook
./install`}</code>
        </pre>
      </section>

      <section className="feature-block wrap">
        <h2>What you need</h2>
        <div className="table-wrap">
          <table>
            <tbody>
              <tr>
                <td>Mac app</td>
                <td>macOS 14 or newer</td>
              </tr>
              <tr>
                <td>iPhone app</td>
                <td>iOS 17 or newer, installed from Xcode</td>
              </tr>
              <tr>
                <td>Building it</td>
                <td>Xcode. The current build was made with Xcode 26.2.</td>
              </tr>
              <tr>
                <td>Canvas</td>
                <td>A student account that is allowed to create access tokens</td>
              </tr>
            </tbody>
          </table>
        </div>
      </section>
    </article>
  );
}
