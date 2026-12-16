import type { Project } from '../data/project';

const modules = import.meta.glob<Project>('../data/projects/*.ts', { eager: true, import: 'default' });

export const projects = Object.values(modules).sort((left, right) => left.order - right.order);
