// A TypeScript module, shown here because Finder and Quick Look treat `.ts` as video.

type Preview = {
  file: string;
  language: string;
};

export function describe(file: string): Preview {
  const language = file.endsWith(".ts") ? "typescript" : "text";
  return { file, language };
}

const samples: Preview[] = [describe("Sample.ts")];
for (const sample of samples) {
  console.log(`${sample.file} is ${sample.language}`);
}
