-- =====================================================================
-- Fase 2 · Botones debajo del gasto y modo inline (solo agrega funciones)
--   editar_gasto(p)           → cambia categoría o método de pago desde un botón
--   eliminar_gasto(p)         → botón "Deshacer"
--   registrar_gasto_inline(p) → @Gestor_de_gastos_05_bot 12 pizza (individual o 50/50)
-- Cada función revisa que el gasto sea de quien tocó el botón.
-- Requiere haber ejecutado antes fase1_metodo_pago_racha.sql.
-- Supabase > SQL Editor > New query > pegar todo > Run
-- =====================================================================

create or replace function public.editar_gasto(p jsonb)
returns jsonb
language plpgsql
as $$
declare
  v_id     bigint := (p->>'id')::bigint;
  v_cat    smallint;
  v_metodo text := nullif(p->>'metodo_pago', '');
  v_row    record;
begin
  if p ? 'categoria' then
    select categoria_id into v_cat from categorias where nombre = p->>'categoria';
    if v_cat is null then
      return jsonb_build_object('ok', false, 'error', 'categoria_desconocida');
    end if;
  end if;

  update transacciones t
     set categoria_id = coalesce(v_cat, t.categoria_id),
         metodo_pago  = coalesce(v_metodo, t.metodo_pago)
    from usuarios u
   where t.id = v_id
     and u.usuario_id = t.usuario_id
     and u.telegram_user_id = (p->>'telegram_user_id')::bigint
  returning t.id, t.total, t.metodo_pago, t.categoria_id into v_row;

  if not found then   -- no existe o es de otro usuario
    return jsonb_build_object('ok', false, 'error', 'no_encontrado');
  end if;

  return jsonb_build_object(
    'ok', true, 'id', v_row.id, 'total', v_row.total, 'metodo_pago', v_row.metodo_pago,
    'categoria', (select nombre from categorias where categoria_id = v_row.categoria_id)
  );
end;
$$;

create or replace function public.eliminar_gasto(p jsonb)
returns jsonb
language plpgsql
as $$
declare
  v_row record;
begin
  delete from transacciones t
   using usuarios u
   where t.id = (p->>'id')::bigint
     and u.usuario_id = t.usuario_id
     and u.telegram_user_id = (p->>'telegram_user_id')::bigint
  returning t.id, t.total into v_row;   -- los artículos se borran en cascada

  if not found then   -- no existe o es de otro usuario
    return jsonb_build_object('ok', false, 'error', 'no_encontrado');
  end if;
  return jsonb_build_object('ok', true, 'id', v_row.id, 'total', v_row.total);
end;
$$;

-- Gasto desde el modo inline. Si es compartido, "total" llega ya con la parte del usuario
-- y "total_compartido" con el monto completo.
create or replace function public.registrar_gasto_inline(p jsonb)
returns jsonb
language plpgsql
as $$
declare
  r jsonb;
begin
  r := public.registrar_gasto(p);
  if coalesce((p->>'compartido')::boolean, false) then
    update transacciones
       set compartido = true, parte_usuario = (p->>'total')::numeric
     where id = (r->>'id')::bigint;
  end if;
  return r || jsonb_build_object('compartido', coalesce((p->>'compartido')::boolean, false));
end;
$$;

grant execute on function public.editar_gasto(jsonb)           to service_role;
grant execute on function public.eliminar_gasto(jsonb)         to service_role;
grant execute on function public.registrar_gasto_inline(jsonb) to service_role;
notify pgrst, 'reload schema';
