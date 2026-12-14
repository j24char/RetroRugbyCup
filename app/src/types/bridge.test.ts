import fs from "node:fs";
import path from "node:path";
import Ajv2020 from "ajv/dist/2020";

test("sample match.start and engine.ready envelopes validate", () => {
  const schema = JSON.parse(
    fs.readFileSync(
      path.resolve(__dirname, "../../../schema/bridge.schema.json"),
      "utf8",
    ),
  );
  const ajv = new Ajv2020({ allErrors: true });
  const validate = ajv.compile({ ...schema, $ref: "#/$defs/CommandEnvelope" });
  const envelope = { type: "match.start", payload: "invalid" };
  expect(validate(envelope)).toBe(false);

  const readyAjv = new Ajv2020({ allErrors: true });
  const readySchema = readyAjv.compile({
    ...schema,
    $ref: "#/$defs/EventEnvelope",
  });

  expect(
    readySchema({ type: "engine.ready", payload: { version: "4.7.2" } }),
  ).toBe(true);
});

test("shared bridge fixtures validate as command or event envelopes", () => {
  const schema = JSON.parse(
    fs.readFileSync(
      path.resolve(__dirname, "../../../schema/bridge.schema.json"),
      "utf8",
    ),
  );
  const fixtureNames = [
    "engine_ready.json",
    "match_pause.json",
    "match_resume.json",
    "match_stats.json",
    "match_full_time.json",
  ];

  for (const fixtureName of fixtureNames) {
    const fixture = JSON.parse(
      fs.readFileSync(
        path.resolve(__dirname, "../../../schema/fixtures", fixtureName),
        "utf8",
      ),
    );
    const ajv = new Ajv2020({ allErrors: true });
    const ref =
      fixture.type === "match.pause" || fixture.type === "match.resume"
        ? "#/$defs/CommandEnvelope"
        : "#/$defs/EventEnvelope";
    const validate = ajv.compile({ ...schema, $ref: ref });
    expect(validate(fixture)).toBe(true);
  }
});

test("Godot's match.full_time payload is a valid MatchResult (STA-02)", () => {
  const schema = JSON.parse(
    fs.readFileSync(
      path.resolve(__dirname, "../../../schema/bridge.schema.json"),
      "utf8",
    ),
  );
  const fixture = JSON.parse(
    fs.readFileSync(
      path.resolve(__dirname, "../../../schema/fixtures/match_full_time.json"),
      "utf8",
    ),
  );
  const ajv = new Ajv2020({ allErrors: true });
  const validate = ajv.compile({ ...schema, $ref: "#/$defs/MatchResult" });
  const valid = validate(fixture.payload);
  expect(validate.errors ?? []).toEqual([]);
  expect(valid).toBe(true);
  expect(Object.keys(fixture.payload.playerStats)).toHaveLength(46);
  expect(Object.keys(fixture.payload.teamStats).sort()).toEqual([
    "away",
    "home",
  ]);
});
