             Internet
                 │
          ┌──────▼──────┐
          │   ALB (80)  │
          └──────┬──────┘
                 │
         (routes only to frontend)
                 │
       ┌─────────▼─────────┐
       │ Frontend Service  │   (nginx + react static files)
       │  (ECS task, EC2)  │
       └─────────┬─────────┘
                 │
       (proxy /api calls to rails:3000 via Service Connect)
                 │
       ┌─────────▼─────────┐
       │   Rails Service   │   (Rails API backend)
       │  (ECS task, EC2)  │
       └───────────────────┘


namespace:
  frontend
  backend


Public access: only to ALB → Frontend.

Internal access: Frontend → Rails using Service Connect DNS (rails:3000).

Security: Rails is never exposed to the public internet.

Flexibility: If you add more backend services later, they can also be connected via Service Connect DNS.# sample-ecs-service
