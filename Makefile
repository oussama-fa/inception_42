COMPOSE_FL = srcs/docker-compose.yml
DATA_PATH = /home/oufarah/data
WORDPRESS_DT = $(DATA_PATH)/wp 
MARIADB_DT = $(DATA_PATH)/db 

all: setup
	docker compose -f $(COMPOSE_FL) up --build 
setup:
	mkdir -p $(WORDPRESS_DT)
	mkdir -p $(MARIADB_DT)
build:
	docker compose -f $(COMPOSE_FL) build
up:
	docker compose -f $(COMPOSE_FL) up 
down:
	docker compose -f $(COMPOSE_FL) down
clean:
	docker compose -f $(COMPOSE_FL) down --rmi all --volumes
fclean: clean
	docker system prune -af
	# rm -rf $(WORDPRESS_DT)
	# rm -rf $(MARIADB_DT)
re: fclean all

ps:
	docker compose -f $(COMPOSE_FL) ps
logs:
	docker compose -f $(COMPOSE_FL) logs -f
