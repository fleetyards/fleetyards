// oxlint (.oxlintrc.json) does the linting. It reads only the <script> of a
// .vue file and runs its type-aware rules on .ts files alone, so ESLint stays
// for what is left: template accessibility and type-aware rules in SFCs.
import tanstackQuery from "@tanstack/eslint-plugin-query";
import compatPlugin from "eslint-plugin-compat";
import importPlugin from "eslint-plugin-import";
import pluginVue from "eslint-plugin-vue";
import vuejsAccessibility from "eslint-plugin-vuejs-accessibility";
import tsPlugin from "@typescript-eslint/eslint-plugin";
import tsParser from "@typescript-eslint/parser";

export default [
  ...pluginVue.configs["flat/base"],
  {
    files: ["app/frontend/**/*.vue"],
    languageOptions: {
      parserOptions: {
        parser: tsParser,
        projectService: true,
        extraFileExtensions: [".vue"],
        tsconfigRootDir: import.meta.dirname,
      },
    },
    // Registered without rules so their eslint-disable comments, which oxlint
    // honours, still resolve here.
    plugins: {
      "@tanstack/query": tanstackQuery,
      compat: compatPlugin,
      import: importPlugin,
      "vuejs-accessibility": vuejsAccessibility,
      "@typescript-eslint": tsPlugin,
    },
    linterOptions: {
      reportUnusedDisableDirectives: "off",
    },
    rules: {
      "vue/block-lang": [
        "error",
        { script: { lang: ["ts"], allowNoLang: false } },
      ],

      "vuejs-accessibility/label-has-for": [
        "error",
        { required: { some: ["nesting", "id"] } },
      ],
      "vuejs-accessibility/media-has-caption": "warn",
      "vuejs-accessibility/heading-has-content": [
        "error",
        { accessibleDirectives: ["safe-html"] },
      ],
      "vuejs-accessibility/anchor-has-content": [
        "error",
        { accessibleDirectives: ["safe-html"] },
      ],

      "@typescript-eslint/await-thenable": "error",
      "@typescript-eslint/no-array-delete": "error",
      "@typescript-eslint/no-base-to-string": "error",
      "@typescript-eslint/no-duplicate-type-constituents": "error",
      "@typescript-eslint/no-floating-promises": [
        "error",
        { ignoreVoid: true, ignoreIIFE: true },
      ],
      "@typescript-eslint/no-for-in-array": "error",
      "@typescript-eslint/no-implied-eval": "error",
      "@typescript-eslint/no-misused-promises": [
        "error",
        { checksVoidReturn: { attributes: false } },
      ],
      "@typescript-eslint/no-unsafe-unary-minus": "error",
      "@typescript-eslint/only-throw-error": "error",
      "@typescript-eslint/restrict-plus-operands": "error",
      "@typescript-eslint/restrict-template-expressions": "error",
      "@typescript-eslint/unbound-method": "error",
    },
  },
];
