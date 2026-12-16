import type { Locale } from './localization';

export type Localized<T = string> = Record<Locale, T>;

export interface ProjectMedia {
  src: string;
  alt: Localized;
  caption?: Localized;
  /** Still image for videos, shown until they play. */
  poster?: string;
  /** Width and height in pixels; reserves the space before the file has loaded. */
  size?: [number, number];
}

export type ProjectDiagram = 'safe-field' | 'agent-workflow' | 'story-chain' | 'encoding-route';

export interface ProjectSection {
  title: Localized;
  body: Localized<string[]>;
  points?: Localized<string[]>;
  media?: ProjectMedia[];
  mediaLayout?: 'wide' | 'pair' | 'portrait';
  diagram?: ProjectDiagram;
  /** QR code beside the text; clicking it opens the same address. */
  qrCode?: { href: string; image: ProjectMedia };
}

export interface ProjectLink {
  href: string;
  label: Localized;
}

export interface Project {
  id: string;
  order: number;
  title: string;
  /** Apps get their own section, below the games. */
  category?: 'app';
  featured?: boolean;
  thumbnail: ProjectMedia;
  /** One sentence: what it is. */
  pitch: Localized;
  /** One sentence for the card: what is technically interesting about it. */
  highlight: Localized;
  /** Strongest external proof, if there is one. */
  result?: Localized;
  role: Localized;
  period: Localized;
  stack: string[];
  hero: ProjectMedia;
  sections: ProjectSection[];
  /** What was not made by me, or was made with help. */
  credits: Localized;
  links: ProjectLink[];
}
