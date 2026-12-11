-- =====================================================================
-- Fase 1 · Base de datos para las nuevas funciones (solo agrega cosas)
--   - transacciones.metodo_pago           → para el teclado de confirmación (Fase 2)
--   - transacciones.compartido / parte     → para gastos 50/50 del modo inline (Fase 2)
--   - estadisticas_usuario(telegram_id)    → racha sin gastos hormiga + promedio por categoría
-- No borra ni modifica datos existentes. Se puede ejecutar más de una vez.
-- Supabase > SQL Editor > New query > pegar todo > Run
-- =====================================================================

-- 1) Método de pago (opcional: los gastos antiguos quedan en null = "sin indicar")
alter table transacciones add column if not exists metodo_pago text;
do $$ begin
  alter table transacciones add constraint transacciones_metodo_pago_chk
    check (metodo_pago is null or metodo_pago in ('efectivo', 'tarjeta_debito', 'tarjeta_credito', 'transferencia', 'otro'));
exception when duplicate_object then null; end $$;

-- 2) Gasto compartido: total = lo que pagó el usuario; parte_usuario = lo que realmente le toca
alter table transacciones add column if not exists compartido boolean not null default false;
alter table transacciones add column if not exists parte_usuario numeric(12,2);

-- 3) Estadísticas para alertas y rachas (solo lectura)
--    Gasto hormiga = compra pequeña (menos de $5) en Comida, Entretenimiento, Compras u Otros.
create or replace function public.estadisticas_usuario(p_usuario bigint, p_umbral_hormiga numeric default 5)
returns jsonb
language plpgsql
stable
as $$
declare
  v_uid     bigint;
  v_hoy     date := (now() at time zone 'America/Guayaquil')::date;
  v_ultimo  date;
  v_primero date;
begin
  select usuario_id into v_uid from usuarios where telegram_user_id = p_usuario;
  if v_uid is null then
    return jsonb_build_object('racha_sin_hormiga', 0, 'promedios', '[]'::jsonb);
  end if;

  select max(t.fecha) into v_ultimo
  from transacciones t join categorias c on c.categoria_id = t.categoria_id
  where t.usuario_id = v_uid and t.total < p_umbral_hormiga
    and c.nombre in ('Comida', 'Entretenimiento', 'Compras', 'Otros');

  select min(fecha) into v_primero from transacciones where usuario_id = v_uid;

  return jsonb_build_object(
    -- días seguidos (hasta hoy) sin gastos hormiga; se cuenta desde el primer gasto registrado
    'racha_sin_hormiga', greatest(0, v_hoy - coalesce(v_ultimo, v_primero - 1, v_hoy)),
    'ultimo_hormiga', v_ultimo,
    -- promedio por compra en cada categoría, últimos 90 días sin contar hoy
    'promedios', coalesce((
      select jsonb_agg(jsonb_build_object('categoria', x.nombre, 'promedio', x.promedio, 'compras', x.compras))
      from (
        select c.nombre, round(avg(t.total), 2) as promedio, count(*) as compras
        from transacciones t join categorias c on c.categoria_id = t.categoria_id
        where t.usuario_id = v_uid and t.fecha >= v_hoy - 90 and t.fecha < v_hoy
        group by c.nombre
      ) x
    ), '[]'::jsonb)
  );
end;
$$;

grant execute on function public.estadisticas_usuario(bigint, numeric) to service_role;
notify pgrst, 'reload schema';
