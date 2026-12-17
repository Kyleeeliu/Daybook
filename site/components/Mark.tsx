export function Mark({ size = 28 }: { size?: number }) {
  return (
    <span className="mark" style={{ width: size, height: size, fontSize: size * 0.56 }} aria-hidden="true">
      D
    </span>
  );
}
