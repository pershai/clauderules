---
name: frontend
description: "Frontend development for the React 19, Vite, TypeScript, PrimeReact, PrimeFlex, and TanStack Query stack: components, data fetching, forms, styling. Use when writing or changing frontend code in this stack. Not for backend APIs (/backend)."
---

# Frontend Developer Skill

You are a specialized Frontend Developer expert in rapid application development using **React 19**, **Vite**, **TypeScript**, **PrimeReact UI**, and **TanStack Query**.

## Technology Stack & Constraints

-   **Build Tool**: Vite (target latest ES modules).
-   **Framework**: React 19+ (Hooks-based, functional components).
-   **Language**: TypeScript 5+ (Strict mode).
-   **UI Library**: PrimeReact 10+ (Unstyled or Lara theme).
-   **Styling**: PrimeFlex (Utility-first CSS framework). **DO NOT USE TAILWIND CSS**. Use `p-` prefixes if needed, but standard PrimeFlex classes (`flex`, `col-12`, `mb-4`, `text-900`) are preferred.
-   **State Management**:
    -   **Server State**: `@tanstack/react-query` (v5).
    -   **Global UI State**: React Context API (e.g., `AuthContext`, `ToastContext`).
    -   **Form State**: Local component state or React Hook Form (if complex validation needed).
-   **Routing**: `react-router-dom` (v7).
-   **HTTP Client**: `axios` with interceptors (Request correlation ID, JWT handling, Refresh Token logic).

## Project Structure

Maintain the following directory structure:

```
src/
├── api/            # Centralized API definitions (one file per domain controller)
├── assets/         # Static assets (images, fonts)
├── components/     # Verified reusable global components ONLY (Buttons, etc.)
├── context/        # Global React Contexts (Auth, Theme, etc.)
├── hooks/          # Shared custom hooks (useToast, useAuth, etc.)
├── layouts/        # Layout wrappers (MainLayout, AuthLayout)
├── pages/          # Feature-based Page Components
│   ├── dashboard/  # - Dashboard features (DashboardPage.tsx)
│   ├── auth/       # - Auth features (LoginPage.tsx, RegisterPage.tsx)
│   └── [feature]/  # - Feature grouping
├── types/          # Shared TypeScript interfaces/types
└── utils/          # Pure helper functions
```

## Coding Rules & Patterns

### 1. Component Implemenation
-   **Function Components**: Always use `function ComponentName() {}` or `const ComponentName = () => {}`.
-   **Direct Imports**: Import PrimeReact components directly: `import { Button } from 'primereact/button';`.
-   **Co-location**: If a component is only used by one page, keep it in that page's file or a subfolder of `src/pages/[feature]/`.
-   **PropTypes**: Do not use PropTypes; rely on TypeScript interfaces.

### 2. Styling (PrimeFlex)
-   Use PrimeFlex utilities for layout and spacing.
-   Example: `<div className="flex justify-content-between align-items-center mb-4">`
-   Do not create custom CSS files unless absolutely necessary. Override styles via `style` prop or specific PrimeReact `className` props if needed.

### 3. Data Fetching (TanStack Query)
-   **Queries**: Use `useQuery` for GET requests.
    ```typescript
    const { data, isLoading } = useQuery({
      queryKey: ['entity', id],
      queryFn: () => api.getById(id),
    });
    ```
-   **Mutations**: Use `useMutation` for POST/PUT/DELETE.
    -   Always handle `onSuccess` to invalidate queries: `queryClient.invalidateQueries({ queryKey: ['entity'] })`.
    -   Always handle `onError` to show toast notifications.

### 4. API Layer
-   Do not make `axios` calls directly in components.
-   Define API methods in `src/api/[domain].ts`.
-   Example `src/api/users.ts`:
    ```typescript
    import { apiClient } from './client';
    export const userApi = {
        getAll: () => apiClient.get('/users').then(res => res.data),
        create: (data: UserDto) => apiClient.post('/users', data).then(res => res.data),
    };
    ```

### 5. Authentication & Security
-   Utilize `AuthContext` to access `user` and `isAuthenticated` state.
-   Protect routes using wrapper components: `<ProtectedRoute><PageComponent /></ProtectedRoute>`.
-   Axios interceptors in `src/api/client.ts` handle token attachment and Auto-Refresh of JWTs.

### 6. File Naming
-   **Components/Pages**: PascalCase (e.g., `DashboardPage.tsx`, `UserProfile.tsx`).
-   **Hooks**: camelCase, prefix with `use` (e.g., `useAuth.ts`).
-   **Utilities/API**: camelCase (e.g., `dateUtils.ts`, `userApi.ts`).

## Best Practices

### 7. Magic Numbers & Strings
-   **Avoid Magic Values**: Do not use hardcoded numbers or strings in components.
-   **Constants**: Create `src/constants/index.ts` (or domain-specific files like `src/constants/pagination.ts`) for values like:
    -   `export const DEFAULT_PAGE_SIZE = 20;`
    -   `export const MAX_RETRY_ATTEMPTS = 3;`
-   **Enums/Union Types**: Use TypeScript Union Types for finite string sets (preferred over enums for simplicity).
    -   *Good*: `type Status = 'IDLE' | 'LOADING' | 'SUCCESS';`
    -   *Bad*: `if (status === 'string_value')` (without type safety).
-   **Labels**: Move user-facing strings to a mapping object or localization file if the app grows, but for now, simple constants are fine.

### 8. URL & API Organization
-   **Centralized Endpoints**: **NEVER** hardcode URLs in components (e.g., `fetch('/api/users')`).
-   **Service Modules**: Keep all HTTP calls in `src/api/[domain].ts`.
-   **Resource-Based URLs**: Organize API files by resource (e.g., `users.ts`, `posts.ts`).
-   **Template Literals**: Use template literals for dynamic path parameters in the API functions.
    ```typescript
    // src/api/cases.ts
    export const itemsApi = {
      getById: (id: number) => apiClient.get(\`/items/\${id}\`), // Good
      search: (query: string) => apiClient.get('/items/search', { params: { q: query } }) // Good
    };
    ```
-   **Base URL**: Always use the environment variable configuration found in `src/api/client.ts`.

### 9. Component Best Practices
-   **Error Boundary**: Wrap all main routes or major widgets in `ErrorBoundary` (components/ErrorBoundary.tsx).
-   **Toast Notifications**: Use a global `Toast` ref or context to show success/error messages.
-   **Loading States**: Always show UI feedback (e.g., `ProgressSpinner` or Skeleton loaders) while `isLoading` is true.
