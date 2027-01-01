import type { ReactNode } from "react";

export const metadata = {
  title: "Akuaponik Ku API",
  description: "API backend untuk Akuaponik Ku",
};

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="id">
      <body>{children}</body>
    </html>
  );
}
