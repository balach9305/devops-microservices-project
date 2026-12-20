from locust import HttpUser, task, constant


class VotingUser(HttpUser):

    wait_time = constant(0.2)

    @task
    def visit_voting_page(self):
        self.client.get(
            "/",
            name="Voting Page"
        )
