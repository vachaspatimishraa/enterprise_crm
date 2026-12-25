import { ValidationPipe } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { DocumentBuilder, SwaggerModule } from '@nestjs/swagger';
import * as compression from 'compression';
import helmet from 'helmet';
import { AppModule } from './app.module';

async function bootstrap() {
  const app = await NestFactory.create(AppModule);

  // Trust Cloudflare / Render reverse proxy for accurate rate-limit client IPs
  const expressApp = app.getHttpAdapter().getInstance();
  if (typeof expressApp?.set === 'function') {
    expressApp.set('trust proxy', 1);
  }

  app.use(helmet());
  // HTTP gzip/deflate compression (Brotli handled by Cloudflare edge CDN)
  const compressionMiddleware =
    (compression as any).default ?? (compression as any);
  app.use(compressionMiddleware());

  app.setGlobalPrefix('api/v1');

  const origins = (
    process.env.CORS_ORIGINS ?? 'http://localhost:3000,http://localhost:8080'
  )
    .split(',')
    .map((o) => o.trim())
    .filter(Boolean);

  app.enableCors({
    origin: origins,
    credentials: true,
    exposedHeaders: ['X-Trace-Id', 'X-Idempotent-Replay', 'Retry-After'],
  });

  app.useGlobalPipes(
    new ValidationPipe({
      whitelist: true,
      forbidNonWhitelisted: true,
      transform: true,
    }),
  );

  const enableSwagger =
    process.env.NODE_ENV !== 'production' ||
    process.env.ENABLE_SWAGGER === 'true';

  if (enableSwagger) {
    const swaggerConfig = new DocumentBuilder()
      .setTitle('TVE Enterprise CRM API')
      .setDescription(
        'Auth, Users, Leads, Calling, Task Management, Attendance & Notifications APIs',
      )
      .setVersion('1.0')
      .addBearerAuth()
      .build();
    const document = SwaggerModule.createDocument(app, swaggerConfig);
    SwaggerModule.setup('api/docs', app, document);
  }

  const port = Number(process.env.PORT ?? 4000);
  await app.listen(port, '0.0.0.0');
  console.log(
    JSON.stringify({
      timestamp: new Date().toISOString(),
      level: 'INFO',
      event: 'SERVER_STARTED',
      port,
      apiPrefix: '/api/v1',
      swaggerEnabled: enableSwagger,
    }),
  );
}

bootstrap();
