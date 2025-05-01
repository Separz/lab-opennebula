#!/bin/bash
#
role=$1

echo "Creando esqueleto para el rol $role"
echo
mkdir -p roles/$role/tasks
touch roles/$role/tasks/main.yml
echo "Para editar el playbool principal del role: vi roles/$role/tasks/main.yml"
mkdir -p roles/$role/templates
echo "Para plantillas cnf.j2 usar directorio: roles/$role/templates"
mkdir -p roles/$role/defaults
echo "Para definir variables predeterminadad: roles/$role/defaults"
echo
echo
echo "No olvidar agregar el role en site.yml, ejemplo:"
echo "..."
echo "  roles:"
echo "    - $role"
