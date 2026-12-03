import type { Metadata } from 'next';
import { DemoStudio } from './DemoStudio';

export const metadata: Metadata = {
  title: 'Interactive App Preview',
  description:
    'Explore the Freshly household pantry app in an interactive mobile preview.',
};

export default function DemoPage() {
  return <DemoStudio />;
}
