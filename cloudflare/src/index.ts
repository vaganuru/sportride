import { DurableObject } from "cloudflare:workers";

interface Env {
  RAILS: DurableObjectNamespace<RailsContainer>;
  // Secrets (set with `npx wrangler secret put NAME`)
  DATABASE_URL: string;
  SECRET_KEY_BASE: string;
  // Plain vars (wrangler.jsonc "vars")
  APP_HOST?: string;
  RAILS_LOG_LEVEL?: string;
}

const RAILS_PORT = 8080; // Puma port (see Dockerfile CMD)
const IDLE_TIMEOUT_MS = 30 * 60 * 1000; // stop after 30 min without traffic
const BOOT_TIMEOUT_S = 90; // Rails boot + db:prepare

const sleep = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms));

// One Durable Object owns one container running the ThumpNation Rails image (../Dockerfile).
export class RailsContainer extends DurableObject<Env> {
  private ready: Promise<void> | null = null;

  private async boot(): Promise<void> {
    const container = this.ctx.container;
    if (!container) throw new Error("This Durable Object has no container configured");

    if (!container.running) {
      container.start({
        image: container.images.base,
        instance: "standard-1",
        enableInternet: true, // needed to reach the PostgreSQL host
        env: {
          RAILS_ENV: "production",
          DATABASE_URL: this.env.DATABASE_URL,
          SECRET_KEY_BASE: this.env.SECRET_KEY_BASE,
          APP_HOST: this.env.APP_HOST ?? "",
          RAILS_LOG_LEVEL: this.env.RAILS_LOG_LEVEL ?? "info",
          RAILS_MAX_THREADS: "5",
        },
      });
      container
        .monitor()
        .catch((error) => console.error("Rails container exited", error))
        .finally(() => {
          this.ready = null;
        });
    }
    await container.setInactivityTimeout(IDLE_TIMEOUT_MS);

    // Wait until Rails answers its health check.
    const port = container.getTcpPort(RAILS_PORT);
    for (let attempt = 0; attempt < BOOT_TIMEOUT_S; attempt++) {
      try {
        const response = await port.fetch("http://localhost/up");
        if (response.ok) return;
      } catch {
        // not listening yet
      }
      await sleep(1000);
    }
    throw new Error(`Rails did not become healthy within ${BOOT_TIMEOUT_S}s`);
  }

  async fetch(request: Request): Promise<Response> {
    this.ready ??= this.boot().catch((error) => {
      this.ready = null;
      throw error;
    });

    try {
      await this.ready;
    } catch (error) {
      console.error(error);
      return new Response("ThumpNation is starting up. Please refresh in a few seconds.", {
        status: 503,
        headers: { "retry-after": "5" },
      });
    }

    return this.ctx.container!.getTcpPort(RAILS_PORT).fetch(request);
  }
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    // A single named instance is enough for the demo. Action Cable uses PostgreSQL,
    // so more instances can be added later.
    return env.RAILS.getByName("sportride-main").fetch(request);
  },
} satisfies ExportedHandler<Env>;
