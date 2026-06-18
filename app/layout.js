export const metadata = {
  title: "Coolify Next.js Test",
  description: "Minimal Next.js app deployed via the Coolify pipeline",
};

export default function RootLayout({ children }) {
  return (
    <html lang="en">
      <body style={{ margin: 0, fontFamily: "system-ui, sans-serif" }}>
        {children}
      </body>
    </html>
  );
}
