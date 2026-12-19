export const origin = "https://hestia-mac.vercel.app";

export function canonicalUrl(pathname: string): string {
  const path = pathname.replace(/\/$/, "") || "/";
  return path === "/" ? `${origin}/` : `${origin}${path}`;
}
