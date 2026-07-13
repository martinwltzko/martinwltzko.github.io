export interface ProjectImage {
  src?: string;
  alt: string;
  caption?: string;
}

export interface ProjectReferral {
  href: string;
  label: string;
}

export interface Project {
  id: string;
  order: number;
  title: string;
  thumbnail: ProjectImage;
  description: string;
  referral: ProjectReferral;
  carouselDirection?: 'vertical' | 'horizontal';
  mediaAspectRatio?: string;
  screenshots: ProjectImage[];
}
