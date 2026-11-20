// 진입점. 실제 내용은 handler.ts (테스트에서 서버를 띄우지 않고 불러올 수 있게 나눔)
import { handle } from "./handler.ts";

Deno.serve((req) => handle(req));
