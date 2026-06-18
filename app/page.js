export default function Home() {
  return (
    <main
      style={{
        minHeight: "100vh",
        display: "flex",
        flexDirection: "column",
        alignItems: "center",
        justifyContent: "center",
        textAlign: "center",
        padding: "2rem",
      }}
    >
      <h1>Coolify Next.js test app is running</h1>
      <p>Minimal Next.js website deployed via the Coolify pipeline.</p>
    </main>
  );
}
