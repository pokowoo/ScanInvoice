FROM public.ecr.aws/lambda/microvms:al2023-minimal

RUN dnf install -y nodejs22 nodejs22-npm && dnf clean all

WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --omit=dev
COPY agent.mjs tools.mjs server.mjs ./

EXPOSE 8080

CMD ["node", "server.mjs"]
