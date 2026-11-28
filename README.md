# react-native-gesture-handler spec declarations under `skipLibCheck: false`

Type-checks a project that only imports `react-native-gesture-handler`, with `strict` and `skipLibCheck: false`,
on react-native 0.88.1 and TypeScript 7.0.2, against the gesture-handler version named on the command line.

```sh
./repro.sh work 3.6.0-nightly-20261126-9e8effbb4
./repro.sh work 3.3.0
./repro.sh work 3.6.0-nightly-20261126-9e8effbb4 strip-directive
```

`strip-directive` deletes the `@ts-expect-error` line above `NativeProps` in the installed
`lib/typescript/specs/RNGestureHandlerDetectorNativeComponent.d.ts` before the check.

Exit status: 1 while TS2430 shows in a gesture-handler spec declaration, 0 when no diagnostic names a
gesture-handler file, 2 when a step fails or gesture-handler shows another diagnostic.
