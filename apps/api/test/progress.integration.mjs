import { readFile } from "node:fs/promises";
import assert from "node:assert/strict";
import { randomUUID as id } from "node:crypto";
import { test } from "node:test";
import {
  createDatabase,
  ProgressService,
  NutritionService,
  PostgresHealthRepository,
} from "@healthos/database";
import { HealthService } from "@healthos/domain";
import { loadEnvironment, AuthenticationError } from "@healthos/configuration";
import { buildApi } from "../dist/app.js";

test("progress isolates accounts, separates planned intake, versions weigh-ins and requires personal approval", async () => {
  const url = process.env.NUTRITION_TEST_DATABASE_URL,
    { db, close } = createDatabase(url);
  const env = loadEnvironment({
    DATABASE_URL: url,
    REDIS_URL: "redis://localhost",
    KEYCLOAK_ISSUER: "http://localhost",
    KEYCLOAK_AUDIENCE: "test",
    MCP_RESOURCE_URL: "http://localhost/mcp",
    LOG_LEVEL: "silent",
    ...Object.fromEntries(
      Object.entries(process.env).filter(([k]) => k.startsWith("S3_")),
    ),
  });
  const owner = id(),
    other = id(),
    ctx = (sub, client) => ({
      subject: sub,
      clientId: client,
      scopes: new Set(["health:write", "health:read", "plans:write"]),
      requestId: id(),
    });
  const verifier = {
    verify: async (token, _req, scopes) => {
      if (!["app", "other", "assistant", "read"].includes(token))
        throw new AuthenticationError("Sign in", "invalid_token");
      if (token === "read" && scopes.some((s) => s.endsWith("write")))
        throw new AuthenticationError("Read only", "insufficient_scope");
      return ctx(
        token === "other" ? other : owner,
        token === "assistant" ? "healthos-mcp-client" : "healthos-mobile",
      );
    },
  };
  const api = buildApi(
    env,
    new HealthService(new PostgresHealthRepository(db)),
    verifier,
    new NutritionService(db),
    undefined,
    undefined,
    new ProgressService(db),
  );
  const date = new Date().toISOString().slice(0, 10),
    instant = new Date(Date.now() - 1000).toISOString(),
    query = { date, timeZone: "UTC" };
  const post = (name, payload, token = "app") =>
    api.inject({
      method: "POST",
      url: "/v1/progress/" + name,
      headers: { authorization: token },
      payload,
    });
  const write = (value) => ({ id: id(), mutationId: id(), date, value });
  const targets = {
    caloriesKcal: 2200,
    proteinGrams: 125,
    carbohydrateGrams: null,
    fatGrams: null,
    fiberGrams: null,
  };
  try {
    const phoneFixture = JSON.parse(await readFile(new URL("../../mobile/test/fixtures/approved-targets.json", import.meta.url), "utf8"));
    const initial = write({ ...phoneFixture.targets, targetRevision: 0, reason: "Fixture targets" });
    const submitted = await post("propose_nutrition_target_update", initial, "other");
    assert.equal(submitted.statusCode, 200);
    const mobileDay = () => api.inject({
      method: "GET", url: "/v1/nutrition/day", query,
      headers: { authorization: "other" },
    });
    assert.equal((await mobileDay()).json().targets, null);
    const accept = { id: initial.id, mutationId: id(), revision: 1, date, approve: true };
    assert.equal((await post("decide_nutrition_proposal", accept, "other")).statusCode, 200);
    const synced = await mobileDay();
    assert.equal(synced.statusCode, 200);
    assert.deepEqual({ targets: synced.json().targets, revision: synced.json().revision }, phoneFixture);
    assert.deepEqual(synced.json().entries, []);

    const w = write({
      kilograms: 81.4,
      measuredAt: instant,
      note: "synthetic",
    });
    assert.equal((await post("update_weigh_in", w, "read")).statusCode, 403);
    assert.equal((await post("update_weigh_in", w)).statusCode, 200);
    assert.equal((await post("update_weigh_in", w)).statusCode, 200);
    assert.equal(
      (await post("get_progress_summary", query, "other")).json().weights
        .length,
      0,
    );
    assert.equal(
      (
        await post(
          "update_weigh_in",
          { ...w, revision: 1, mutationId: id() },
          "other",
        )
      ).statusCode,
      409,
    );
    const t = {
      method: "PUT",
      url: "/v1/nutrition/targets",
      payload: { mutationId: id(), revision: 0, targets },
    };
    assert.equal(
      (await api.inject({ ...t, headers: { authorization: "assistant" } }))
        .statusCode,
      403,
    );
    assert.equal(
      (await api.inject({ ...t, headers: { authorization: "app" } }))
        .statusCode,
      200,
    );
    const day = new Date(date + "T12:00:00Z");
    day.setUTCDate(day.getUTCDate() - ((day.getUTCDay() + 6) % 7));
    await new HealthService(new PostgresHealthRepository(db)).createMealPlan(
      ctx(owner, "healthos-mobile"),
      {
        weekStartsOn: day.toISOString().slice(0, 10),
        timeZone: "UTC",
        title: "Synthetic",
        publish: true,
        idempotencyKey: id(),
        meals: [
          {
            scheduledAt: instant,
            timeZone: "UTC",
            category: "lunch",
            name: "Synthetic plan",
            portionDescription: "one",
            nutrients: targets,
          },
        ],
      },
    );
    const s = (await post("get_progress_summary", query)).json();
    assert.equal(s.weights.length, 1);
    assert.equal(s.daily.at(-1).planned, 1);
    assert.deepEqual(s.daily.at(-1).nutrients, {});
    assert.equal(s.week.assessedDays, 0);
    assert.equal(
      (await post("set_diary_completeness", write({ complete: true })))
        .statusCode,
      200,
    );
    assert.equal(
      (await post("get_progress_summary", query)).json().daily.at(-1).nutrients
        .caloriesKcal,
      0,
    );
    await post(
      "save_progress_goal",
      write({ mode: "maintain", rateKgWeek: 0, eligible: true }),
    );
    const proposal = write({
      caloriesKcal: 2250,
      reason: "Synthetic adjustment",
      targetRevision: 1,
    });
    assert.equal(
      (await post("propose_nutrition_target_update", proposal, "assistant"))
        .statusCode,
      200,
    );
    assert.equal(
      (await post("get_current_goals", query)).json().targets.targets
        .caloriesKcal,
      2200,
    );
    const decision = {
      id: proposal.id,
      mutationId: id(),
      revision: 1,
      date,
      approve: true,
    };
    assert.equal(
      (await post("decide_nutrition_proposal", decision, "assistant"))
        .statusCode,
      403,
    );
    assert.equal(
      (await post("decide_nutrition_proposal", decision, "other")).statusCode,
      409,
    );
    assert.equal(
      (await post("decide_nutrition_proposal", decision)).statusCode,
      200,
    );
    assert.equal(
      (await post("decide_nutrition_proposal", decision)).statusCode,
      200,
    );
    assert.equal(
      (await post("get_goal_history", query)).json().targets.length,
      2,
    );
    assert.equal(
      (await post("get_coaching_history", query)).json().entries[0].value
        .source,
      "assistant",
    );
    assert.equal(
      (await post("create_weekly_check_in", write({ steps: 6000 }))).json()
        .value.summary.averageKg,
      81.4,
    );
    assert.equal(
      (
        await post("delete_weigh_in", {
          id: w.id,
          revision: 1,
          date,
          mutationId: id(),
        })
      ).statusCode,
      200,
    );
    assert.equal(
      (await post("get_weight_trends", query)).json().measurements.length,
      0,
    );
    const fid = id(),
      bytes = Buffer.from("%PDF-1.4\nSynthetic test report\n%%EOF");
    const path = "/v1/progress/files/" + fid;
    const upload = {
      method: "PUT",
      url: path + "?kind=report&date=" + date,
      headers: {
        authorization: "app",
        "content-type": "application/octet-stream",
      },
      payload: bytes,
    };
    assert.equal(
      (await api.inject({ ...upload, payload: Buffer.from("invalid") }))
        .statusCode,
      400,
    );
    const file = await api.inject(upload);
    if (env.S3_ENDPOINT) {
      assert.equal(file.statusCode, 200, file.body);
      assert.equal((await api.inject(upload)).statusCode, 200);
      assert.equal(
        (await api.inject({ url: path, headers: { authorization: "other" } }))
          .statusCode,
        404,
      );
      const get = await api.inject({
        url: path,
        headers: { authorization: "app" },
      });
      assert.equal(get.statusCode, 200);
      assert.deepEqual(get.rawPayload, bytes);
      assert.equal(get.headers["cache-control"], "private, no-store");
      const measured = write({
        method: "DEXA",
        bodyFatPct: 25,
        leanSoftTissueKg: 55,
        fatFreeMassKg: 58,
        reportId: fid,
      });
      assert.equal(
        (await post("log_body_composition", measured, "other")).statusCode,
        400,
      );
      assert.equal(
        (await post("log_body_composition", measured)).statusCode,
        200,
      );
    } else assert.equal(file.statusCode, 503);
  } finally {
    await api.close();
    await close();
  }
});
