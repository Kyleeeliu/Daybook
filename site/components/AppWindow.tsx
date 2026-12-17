export function AppWindow() {
  return (
    <figure className="window-figure">
      <div className="window">
        <div className="window-main">
          <p className="kicker">Today</p>
          <h2>Due soon</h2>
          <ul>
            <li>
              <i className="dot moss" />
              <span>
                <strong>Lab report</strong>
                <small>Biology</small>
              </span>
              <em>4:00 PM</em>
            </li>
            <li>
              <i className="dot gold" />
              <span>
                <strong>Chapter 12</strong>
                <small>History</small>
              </span>
              <em>11:59 PM</em>
            </li>
            <li>
              <i className="dot slate" />
              <span>
                <strong>Vocab quiz</strong>
                <small>Spanish</small>
              </span>
              <em>Tomorrow</em>
            </li>
          </ul>
        </div>
        <div className="window-tabs" aria-hidden="true">
          <span className="side-item on">Dashboard</span>
          <span className="side-item">Homework</span>
          <span className="side-item">Grades</span>
          <span className="side-item">Modules</span>
          <span className="side-item">Schedule</span>
        </div>
      </div>
      <figcaption>An example day in the Mac app.</figcaption>
    </figure>
  );
}
