package com.example.demo.config.datasource;

import com.zaxxer.hikari.HikariDataSource;
import org.springframework.boot.autoconfigure.jdbc.DataSourceProperties;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Primary;
import org.springframework.data.jpa.repository.config.EnableJpaRepositories;
import org.springframework.transaction.annotation.EnableTransactionManagement;

import javax.sql.DataSource;

/**
 * Tầng cấu hình datasource.
 *
 * <p>Khai báo tường minh DataSource (HikariCP) từ nhóm property
 * {@code spring.datasource.*} và bật quét repository ở
 * {@link #REPOSITORY_PACKAGE}. EntityManagerFactory và TransactionManager
 * vẫn do Spring Boot auto-config tạo, nên mọi property
 * {@code spring.jpa.*} trong application.properties vẫn có tác dụng.
 *
 * <p>Khi cần kết nối thêm DB thứ hai: nhân bản file này sang
 * {@code SecondaryDataSourceConfig}, bỏ {@code @Primary}, trỏ
 * {@code @EnableJpaRepositories} vào package repository riêng và khai báo
 * EntityManagerFactory/TransactionManager tường minh.
 */
@Configuration
@EnableTransactionManagement
@EnableJpaRepositories(basePackages = DataSourceConfig.REPOSITORY_PACKAGE)
public class DataSourceConfig {

    /** Package chứa toàn bộ Spring Data repository của ứng dụng. */
    public static final String REPOSITORY_PACKAGE = "com.example.demo.repository";

    @Bean
    @Primary
    @ConfigurationProperties("spring.datasource")
    public DataSourceProperties dataSourceProperties() {
        return new DataSourceProperties();
    }

    @Bean
    @Primary
    @ConfigurationProperties("spring.datasource.hikari")
    public DataSource dataSource(DataSourceProperties dataSourceProperties) {
        return dataSourceProperties.initializeDataSourceBuilder()
                .type(HikariDataSource.class)
                .build();
    }
}
